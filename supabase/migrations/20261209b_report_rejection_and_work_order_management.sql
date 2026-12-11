begin;

create function public.reject_maintenance_report(
    p_report_id uuid,
    p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_admin_id uuid;
    v_report public.maintenance_reports%rowtype;

begin

    -- Validate administrator

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- Validate rejection reason

    if p_reason is null or trim(p_reason) = '' then
        raise exception 'Rejection reason is required';
    end if;


    -- Retrieve and lock report

    select *
    into v_report
    from public.maintenance_reports
    where report_id = p_report_id
    for update;

    if not found then
        raise exception 'Maintenance report not found';
    end if;


    -- Validate report status

    if v_report.current_status <> 'pending' then
        raise exception 'Only pending reports can be rejected';
    end if;


    -- Block rejection after WorkOrder creation

    if exists (
        select 1
        from public.work_orders
        where report_id = p_report_id
    ) then
        raise exception 'Report already has WorkOrder history';
    end if;


    -- Reject report

    update public.maintenance_reports
    set current_status = 'rejected'
    where report_id = p_report_id;


    -- Record report history

    insert into public.report_status_history (
        report_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        p_report_id,
        'pending',
        'rejected',
        v_admin_id,
        trim(p_reason)
    );


    -- Notify Reporter

    insert into public.notifications (
        user_id,
        report_id,
        title,
        message
    )
    values (
        v_report.reporter_id,
        p_report_id,
        'Maintenance report rejected',
        'Rejection reason: ' || trim(p_reason)
    );

end;
$$;


create function public.update_work_order_details(
    p_work_order_id uuid,
    p_priority text,
    p_due_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_admin_id uuid;
    v_order public.work_orders%rowtype;
    v_technician_user_id uuid;

begin

    -- Validate administrator

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- Validate priority

    if p_priority is null
        or p_priority not in ('normal', 'high')
    then
        raise exception 'Invalid priority';
    end if;


    -- Retrieve and lock WorkOrder

    select *
    into v_order
    from public.work_orders
    where work_order_id = p_work_order_id
    for update;

    if not found then
        raise exception 'WorkOrder not found';
    end if;


    -- Only active WorkOrders may be modified

    if v_order.status not in (
        'pending',
        'assigned',
        'in_progress',
        'awaiting_verification'
    ) then
        raise exception 'WorkOrder is no longer active';
    end if;


    -- Validate changed deadline

    if p_due_at is distinct from v_order.due_at
        and p_due_at is not null
        and p_due_at < now()
    then
        raise exception 'New deadline cannot be in the past';
    end if;


    -- Skip if nothing has changed

    if p_priority = v_order.priority
        and p_due_at is not distinct from v_order.due_at
    then
        return;
    end if;


    -- Update WorkOrder

    update public.work_orders
    set
        priority = p_priority,
        due_at = p_due_at
    where work_order_id = p_work_order_id;


    -- Synchronize report priority

    if v_order.report_id is not null then

        update public.maintenance_reports
        set priority = p_priority
        where report_id = v_order.report_id;

    end if;


    -- Notify assigned technician

    if v_order.technician_id is not null then

        select user_id
        into v_technician_user_id
        from public.technicians
        where technician_id = v_order.technician_id;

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
            'WorkOrder details updated',
            v_order.work_order_code
                || ' has updated priority or deadline. '
                || 'Please review the latest details.'
        );

    end if;

end;
$$;


revoke all on function
    public.reject_maintenance_report(uuid, text),
    public.update_work_order_details(
        uuid, text, timestamptz
    )
from public, anon, authenticated;


grant execute on function
    public.reject_maintenance_report(uuid, text),
    public.update_work_order_details(
        uuid, text, timestamptz
    )
to authenticated;

commit;



--Report rejection does not yet support duplicate-report linking. Priority and deadline changes are not stored in a dedicated audit history. Automatic overdue reminders are not implemented. These are deliberate scope decisions, and the proposed SQL has not been executed against your live database.

--Next, Phase 2.4.1 — Personal notification access, where we will finally allow recipients to retrieve the notifications generated throughout our earlier phases.