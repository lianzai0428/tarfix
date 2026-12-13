begin;

-- 1. Administrator read access to technicians

grant select on public.technicians
to authenticated;

create policy "Admins can read technicians"
on public.technicians
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 2. Administrator read access to technician profiles

create policy "Admins can read technician profiles"
on public.user_profiles
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
    and app_role = 'technician'
);


-- 3. WorkOrder assignment operation

create function public.assign_work_order(
    p_work_order_id uuid,
    p_technician_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_admin_id uuid;
    v_status text;
    v_current_technician uuid;
    v_work_order_code text;
    v_report_id uuid;

    v_technician_user_id uuid;
    v_technician_active boolean;
    v_technician_role text;

begin

    -- Validate administrator

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- Retrieve and lock WorkOrder

    select status,
           technician_id,
           work_order_code,
           report_id
    into v_status,
         v_current_technician,
         v_work_order_code,
         v_report_id
    from public.work_orders
    where work_order_id = p_work_order_id
    for update;

    if not found then
        raise exception 'WorkOrder not found';
    end if;


    -- Validate WorkOrder eligibility

    if v_status <> 'pending'
        or v_current_technician is not null
    then
        raise exception
            'WorkOrder must be pending and unassigned';
    end if;


    -- Retrieve and lock technician

    select t.user_id,
           t.is_active,
           up.app_role
    into v_technician_user_id,
         v_technician_active,
         v_technician_role
    from public.technicians t
    join public.user_profiles up
        on up.user_id = t.user_id
    where t.technician_id = p_technician_id
    for update of t;

    if not found then
        raise exception 'Technician not found';
    end if;


    -- Validate technician eligibility

    if not v_technician_active then
        raise exception 'Technician is inactive';
    end if;

    if v_technician_role is distinct from 'technician'
    then
        raise exception 'Invalid technician account';
    end if;


    -- Assign technician

    update public.work_orders
    set technician_id = p_technician_id,
        status = 'assigned'
    where work_order_id = p_work_order_id;


    -- Record assignment history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        p_work_order_id,
        'pending',
        'assigned',
        v_admin_id,
        'Technician assigned to WorkOrder'
    );


    -- Notify assigned technician

    insert into public.notifications (
        user_id,
        report_id,
        work_order_id,
        title,
        message
    )
    values (
        v_technician_user_id,
        v_report_id,
        p_work_order_id,
        'New maintenance assignment',
        'You have been assigned to ' || v_work_order_code
    );

end;
$$;


-- 4. Restrict RPC execution

revoke all on function
    public.assign_work_order(uuid, uuid)
from public, anon, authenticated;

grant execute on function
    public.assign_work_order(uuid, uuid)
to authenticated;

commit;