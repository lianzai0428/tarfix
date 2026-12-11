begin;

create function public.verify_work_order(
    p_work_order_id uuid,
    p_maintenance_record_id uuid,
    p_approved boolean,
    p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_admin_id uuid;
    v_order public.work_orders%rowtype;
    v_record public.maintenance_records%rowtype;

    v_technician_user_id uuid;
    v_reporter_id uuid;
    v_report_status text;

    v_new_status text;
    v_note text;

begin

    -- 1. Validate administrator authority

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- 2. Validate verification inputs

    if p_approved is null then
        raise exception 'Verification decision is required';
    end if;

    if p_maintenance_record_id is null then
        raise exception 'Maintenance record is required';
    end if;

    v_note := nullif(trim(p_note), '');

    if not p_approved and v_note is null then
        raise exception 'Reason for further maintenance is required';
    end if;


    -- 3. Retrieve and lock WorkOrder

    select *
    into v_order
    from public.work_orders
    where work_order_id = p_work_order_id
    for update;

    if not found then
        raise exception 'WorkOrder not found';
    end if;

    if v_order.status <> 'awaiting_verification' then
        raise exception 'WorkOrder must be awaiting verification';
    end if;


    -- 4. Retrieve latest maintenance record

    select *
    into v_record
    from public.maintenance_records
    where work_order_id = p_work_order_id
    order by recorded_at desc, maintenance_record_id desc
    limit 1;

    if not found then
        raise exception 'No maintenance record found';
    end if;

    if v_record.maintenance_record_id
        is distinct from p_maintenance_record_id
    then
        raise exception 'Maintenance record has changed. Refresh and try again';
    end if;

    if v_record.technician_id
        is distinct from v_order.technician_id
    then
        raise exception 'Maintenance record assignment mismatch';
    end if;


    -- 5. Validate maintenance outcome

    if p_approved and v_record.outcome <> 'completed' then
        raise exception 'Only completed maintenance can be approved';
    end if;


    -- 6. Identify notification recipient

    select user_id
    into v_technician_user_id
    from public.technicians
    where technician_id = v_order.technician_id;

    if not found then
        raise exception 'Assigned technician not found';
    end if;


    -- 7. Validate associated report, if applicable

    if v_order.report_id is not null then

        select reporter_id, current_status
        into v_reporter_id, v_report_status
        from public.maintenance_reports
        where report_id = v_order.report_id
        for update;

        if not found then
            raise exception 'Maintenance report not found';
        end if;

        if v_report_status <> 'in_progress' then
            raise exception 'Maintenance report must be in progress';
        end if;

    end if;


    -- 8. Apply verification decision

    if p_approved then

        v_new_status := 'closed';

        v_note := coalesce(
            v_note,
            'Administrator verified maintenance completion'
        );

        update public.work_orders
        set
            status = 'closed',
            completed_at = now()
        where work_order_id = p_work_order_id;

    else

        v_new_status := 'in_progress';

        update public.work_orders
        set
            status = 'in_progress',
            completed_at = null
        where work_order_id = p_work_order_id;

    end if;


    -- 9. Record WorkOrder history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        p_work_order_id,
        'awaiting_verification',
        v_new_status,
        v_admin_id,
        v_note
    );


    -- 10. Notify assigned technician

    insert into public.notifications (
        user_id,
        report_id,
        work_order_id,
        title,
        message
    )
    values (
        v_technician_user_id,
        v_order.report_id,
        p_work_order_id,

        case
            when p_approved
                then 'Maintenance verified'
            else 'Further maintenance required'
        end,

        v_order.work_order_code || ': ' || v_note
    );


    -- 11. Synchronize report upon successful verification

    if p_approved and v_order.report_id is not null then

        update public.maintenance_reports
        set
            current_status = 'resolved',
            resolved_at = now()
        where report_id = v_order.report_id;


        -- Record reporter-facing status history

        insert into public.report_status_history (
            report_id,
            old_status,
            new_status,
            changed_by,
            note
        )
        values (
            v_order.report_id,
            'in_progress',
            'resolved',
            v_admin_id,
            'Administrator verified maintenance completion'
        );


        -- Notify original reporter

        insert into public.notifications (
            user_id,
            report_id,
            work_order_id,
            title,
            message
        )
        values (
            v_reporter_id,
            v_order.report_id,
            p_work_order_id,
            'Maintenance report resolved',
            'Maintenance has been completed and verified.'
        );

    end if;

end;
$$;


-- Restrict function execution

revoke all on function
    public.verify_work_order(uuid, uuid, boolean, text)
from public, anon, authenticated;

grant execute on function
    public.verify_work_order(uuid, uuid, boolean, text)
to authenticated;

commit;