begin;

grant select on public.maintenance_records
to authenticated;


-- Administrators can read all maintenance records

create policy "Admins can read maintenance records"
on public.maintenance_records
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- Technicians can read records of assigned WorkOrders

create policy "Technicians can read assigned maintenance records"
on public.maintenance_records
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
            maintenance_records.work_order_id
        and t.user_id = (select auth.uid())
    )
);


create function public.submit_maintenance_record(
    p_work_order_id uuid,
    p_findings text,
    p_action_taken text,
    p_outcome text,
    p_fault_cause text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_user_id uuid;
    v_order public.work_orders%rowtype;

    v_technician_user_id uuid;
    v_technician_active boolean;

    v_record_id uuid;

begin

    -- Validate technician role

    v_user_id := auth.uid();

    if v_user_id is null
        or tarfix_private.current_app_role()
            is distinct from 'technician'
    then
        raise exception 'Technician access required';
    end if;


    -- Validate required inputs

    if p_findings is null
        or trim(p_findings) = ''
    then
        raise exception 'Findings are required';
    end if;

    if p_action_taken is null
        or trim(p_action_taken) = ''
    then
        raise exception 'Action taken is required';
    end if;

    if p_outcome is null
        or p_outcome not in (
            'completed',
            'partially_completed',
            'replacement_required',
            'unable_to_complete'
        )
    then
        raise exception 'Invalid maintenance outcome';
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


    -- Verify assignment ownership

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


    -- Verify WorkOrder status

    if v_order.status <> 'in_progress' then
        raise exception 'WorkOrder must be in progress';
    end if;


    -- Insert maintenance record

    insert into public.maintenance_records (
        work_order_id,
        technician_id,
        findings,
        fault_cause,
        action_taken,
        outcome
    )
    values (
        p_work_order_id,
        v_order.technician_id,
        trim(p_findings),
        nullif(trim(p_fault_cause), ''),
        trim(p_action_taken),
        p_outcome
    )
    returning maintenance_record_id
    into v_record_id;


    -- Update WorkOrder status

    update public.work_orders
    set status = 'awaiting_verification'
    where work_order_id = p_work_order_id;


    -- Record status history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        p_work_order_id,
        'in_progress',
        'awaiting_verification',
        v_user_id,
        'Maintenance record submitted. Outcome: '
            || p_outcome
    );


    -- Notify administrators

    insert into public.notifications (
        user_id,
        report_id,
        work_order_id,
        title,
        message
    )
    select
        up.user_id,
        v_order.report_id,
        p_work_order_id,
        'Maintenance awaiting verification',
        'WorkOrder ' || v_order.work_order_code
            || ' has been submitted for verification.'
    from public.user_profiles up
    where up.app_role = 'admin';


    return v_record_id;

end;
$$;


-- Restrict function execution

revoke all on function
    public.submit_maintenance_record(
        uuid, text, text, text, text
    )
from public, anon, authenticated;

grant execute on function
    public.submit_maintenance_record(
        uuid, text, text, text, text
    )
to authenticated;

commit;