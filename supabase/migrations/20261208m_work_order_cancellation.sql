begin;

create function public.cancel_work_order(
    p_work_order_id uuid,
    p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_admin_id uuid;
    v_order public.work_orders%rowtype;

    v_reporter_id uuid;
    v_report_status text;

    v_event_status text;
    v_technician_user_id uuid;

begin

    -- 1. Validate administrator authority

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- 2. Validate cancellation reason

    if p_reason is null or trim(p_reason) = '' then
        raise exception 'Cancellation reason is required';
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


    -- 4. Validate WorkOrder status

    if v_order.status not in (
        'pending',
        'assigned',
        'in_progress',
        'awaiting_verification'
    ) then
        raise exception 'WorkOrder cannot be cancelled in its current status';
    end if;


    -- 5. Validate associated report

    if v_order.report_id is not null then

        select reporter_id, current_status
        into v_reporter_id, v_report_status
        from public.maintenance_reports
        where report_id = v_order.report_id
        for update;

        if not found then
            raise exception 'Maintenance report not found';
        end if;

        if v_report_status not in (
            'pending',
            'in_progress',
            'reopened'
        ) then
            raise exception 'Invalid report status for cancellation';
        end if;

    end if;


    -- 6. Retrieve associated event

    if v_order.event_id is not null then

        select status
        into v_event_status
        from public.maintenance_events
        where event_id = v_order.event_id
        for update;

        if not found then
            raise exception 'Maintenance event not found';
        end if;

    end if;


    -- 7. Cancel WorkOrder

    update public.work_orders
    set
        status = 'cancelled',
        completed_at = null
    where work_order_id = p_work_order_id;


    -- 8. Record WorkOrder history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        p_work_order_id,
        v_order.status,
        'cancelled',
        v_admin_id,
        trim(p_reason)
    );


    -- 9. Cancel associated report

    if v_order.report_id is not null then

        update public.maintenance_reports
        set
            current_status = 'cancelled',
            resolved_at = null
        where report_id = v_order.report_id;


        -- Record report history

        insert into public.report_status_history (
            report_id,
            old_status,
            new_status,
            changed_by,
            note
        )
        values (
            v_order.report_id,
            v_report_status,
            'cancelled',
            v_admin_id,
            trim(p_reason)
        );


        -- Notify original Reporter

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
            'Maintenance report cancelled',
            'Cancellation reason: ' || trim(p_reason)
        );

    end if;


    -- 10. Cancel associated scheduled/ongoing event

    if v_order.event_id is not null then

        if v_event_status in ('scheduled', 'ongoing') then

            update public.maintenance_events
            set status = 'cancelled'
            where event_id = v_order.event_id;

        end if;

    end if;


    -- 11. Notify assigned Technician, if any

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
            'WorkOrder cancelled',
            v_order.work_order_code
                || ' has been cancelled. Reason: '
                || trim(p_reason)
        );

    end if;

end;
$$;


-- Restrict function execution

revoke all on function
    public.cancel_work_order(uuid, text)
from public, anon, authenticated;

grant execute on function
    public.cancel_work_order(uuid, text)
to authenticated;

commit;