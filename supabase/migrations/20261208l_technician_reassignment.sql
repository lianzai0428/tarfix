begin;

-- Extend WorkOrderHistory to support reassignment

alter table public.work_order_history
add column old_technician_id uuid
    references public.technicians(technician_id),
add column new_technician_id uuid
    references public.technicians(technician_id);


-- Replace the original status-change constraint

alter table public.work_order_history
drop constraint work_order_history_check;

alter table public.work_order_history
add constraint work_order_history_valid_change
check (
    (
        old_status is distinct from new_status
        and old_technician_id is null
        and new_technician_id is null
    )
    or
    (
        old_technician_id is not null
        and new_technician_id is not null
        and old_technician_id <> new_technician_id
        and old_status is not null
        and old_status in ('assigned', 'in_progress')
        and new_status = 'assigned'
    )
);


-- Reassignment RPC

create function public.reassign_work_order(
    p_work_order_id uuid,
    p_technician_id uuid,
    p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_order public.work_orders%rowtype;
    v_old_user_id uuid;
    v_new_user_id uuid;
    v_active boolean;
    v_role text;
begin

    -- Validate administrator

    if auth.uid() is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- Require reassignment reason

    if p_reason is null or trim(p_reason) = '' then
        raise exception 'Reassignment reason is required';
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

    if v_order.status not in ('assigned', 'in_progress') then
        raise exception 'WorkOrder cannot be reassigned in its current status';
    end if;

    if v_order.technician_id = p_technician_id then
        raise exception 'Technician is already assigned';
    end if;


    -- Retrieve previous technician

    select user_id
    into v_old_user_id
    from public.technicians
    where technician_id = v_order.technician_id;


    -- Validate new technician

    select t.user_id, t.is_active, up.app_role
    into v_new_user_id, v_active, v_role
    from public.technicians t
    join public.user_profiles up
        on up.user_id = t.user_id
    where t.technician_id = p_technician_id
    for update of t;

    if not found then
        raise exception 'Technician not found';
    end if;

    if not v_active then
        raise exception 'Technician is inactive';
    end if;

    if v_role is distinct from 'technician' then
        raise exception 'Invalid technician account';
    end if;


    -- Reassign WorkOrder

    update public.work_orders
    set
        technician_id = p_technician_id,
        status = 'assigned'
    where work_order_id = p_work_order_id;


    -- Preserve reassignment history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        old_technician_id,
        new_technician_id,
        changed_by,
        note
    )
    values (
        p_work_order_id,
        v_order.status,
        'assigned',
        v_order.technician_id,
        p_technician_id,
        auth.uid(),
        trim(p_reason)
    );


    -- Notify previous technician

    insert into public.notifications (
        user_id,
        report_id,
        work_order_id,
        title,
        message
    )
    values (
        v_old_user_id,
        v_order.report_id,
        p_work_order_id,
        'WorkOrder reassigned',
        v_order.work_order_code
            || ' has been reassigned to another technician.'
    );


    -- Notify new technician

    insert into public.notifications (
        user_id,
        report_id,
        work_order_id,
        title,
        message
    )
    values (
        v_new_user_id,
        v_order.report_id,
        p_work_order_id,
        'New reassigned WorkOrder',
        v_order.work_order_code
            || ' has been assigned to you.'
    );

end;
$$;


revoke all on function
    public.reassign_work_order(uuid, uuid, text)
from public, anon, authenticated;

grant execute on function
    public.reassign_work_order(uuid, uuid, text)
to authenticated;

commit;