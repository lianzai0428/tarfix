begin;

-- 1. Technicians can retrieve their own operational record

create policy "Technicians can read own technician record"
on public.technicians
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'technician'
    and user_id = (select auth.uid())
);


-- 2. Technicians can retrieve their assigned WorkOrders

create policy "Technicians can read assigned work orders"
on public.work_orders
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'technician'

    and exists (
        select 1
        from public.technicians t
        where t.technician_id = work_orders.technician_id
        and t.user_id = (select auth.uid())
    )
);


-- 3. Technicians can retrieve assigned WorkOrder history

create policy "Technicians can read assigned work order history"
on public.work_order_history
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'technician'

    and exists (
        select 1
        from public.work_orders wo
        join public.technicians t
            on t.technician_id = wo.technician_id
        where wo.work_order_id =
            work_order_history.work_order_id
        and t.user_id = (select auth.uid())
    )
);


-- 4. Technicians can retrieve associated reports

create policy "Technicians can read assigned reports"
on public.maintenance_reports
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'technician'

    and exists (
        select 1
        from public.work_orders wo
        join public.technicians t
            on t.technician_id = wo.technician_id
        where wo.report_id = maintenance_reports.report_id
        and t.user_id = (select auth.uid())
    )
);


-- 5. Technicians can retrieve associated events

create policy "Technicians can read assigned events"
on public.maintenance_events
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'technician'

    and exists (
        select 1
        from public.work_orders wo
        join public.technicians t
            on t.technician_id = wo.technician_id
        where wo.event_id = maintenance_events.event_id
        and t.user_id = (select auth.uid())
    )
);


-- 6. Start maintenance operation

create function public.start_work_order(
    p_work_order_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_user_id uuid;

    v_order public.work_orders%rowtype;

    v_technician_user_id uuid;
    v_technician_active boolean;

    v_report_status text;
    v_reporter_id uuid;

    v_event_status text;

begin

    -- Validate technician role

    v_user_id := auth.uid();

    if v_user_id is null
        or tarfix_private.current_app_role()
            is distinct from 'technician'
    then
        raise exception 'Technician access required';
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


    -- Validate technician assignment

    select user_id, is_active
    into v_technician_user_id, v_technician_active
    from public.technicians
    where technician_id = v_order.technician_id
    for update;

    if not found
        or v_technician_user_id is distinct from v_user_id
    then
        raise exception 'WorkOrder is not assigned to you';
    end if;

    if not v_technician_active then
        raise exception 'Technician is inactive';
    end if;


    -- Validate WorkOrder status

    if v_order.status <> 'assigned' then
        raise exception 'WorkOrder must be assigned';
    end if;


    -- Validate report-based source

    if v_order.report_id is not null then

        select current_status, reporter_id
        into v_report_status, v_reporter_id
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
            raise exception 'Invalid report status';
        end if;

    end if;


    -- Validate event-based source

    if v_order.event_id is not null then

        select status
        into v_event_status
        from public.maintenance_events
        where event_id = v_order.event_id
        for update;

        if not found then
            raise exception 'Maintenance event not found';
        end if;

        if v_event_status = 'cancelled' then
            raise exception 'Maintenance event is cancelled';
        end if;

    end if;


    -- Start maintenance

    update public.work_orders
    set
        status = 'in_progress',
        started_at = coalesce(started_at, now())
    where work_order_id = p_work_order_id;


    -- Record WorkOrder history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        p_work_order_id,
        'assigned',
        'in_progress',
        v_user_id,
        'Technician started maintenance'
    );


    -- Synchronize report-based maintenance

    if v_order.report_id is not null
        and v_report_status <> 'in_progress'
    then

        update public.maintenance_reports
        set
            current_status = 'in_progress',
            resolved_at = null
        where report_id = v_order.report_id;


        -- Record report status history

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
            'in_progress',
            v_user_id,
            'Technician started maintenance'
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
            'Maintenance in progress',
            'A technician has started maintenance on your report.'
        );

    end if;

end;
$$;


-- 7. Restrict function execution

revoke all on function
    public.start_work_order(uuid)
from public, anon, authenticated;

grant execute on function
    public.start_work_order(uuid)
to authenticated;

commit;