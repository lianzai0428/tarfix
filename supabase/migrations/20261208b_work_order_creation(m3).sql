begin;

-- 1. Allow administrators to read WorkOrders and history

grant select on
    public.work_orders,
    public.work_order_history
to authenticated;

create policy "Admins can read work orders"
on public.work_orders
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);

create policy "Admins can read work order history"
on public.work_order_history
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 2. Generate human-readable WorkOrder codes

create sequence tarfix_private.work_order_code_seq
start with 1
increment by 1;

revoke all on sequence
    tarfix_private.work_order_code_seq
from public, anon, authenticated;


-- 3. Create WorkOrder operation

create function public.create_work_order_from_report(
    p_report_id uuid,
    p_instructions text,
    p_priority text default 'normal',
    p_due_at timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_admin_id uuid;
    v_report_status text;
    v_work_order_id uuid;
    v_code_number text;
    v_work_order_code text;

begin

    -- Validate authenticated administrator

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- Validate input

    if p_instructions is null
        or trim(p_instructions) = ''
    then
        raise exception 'Instructions are required';
    end if;

    if p_priority is null
        or p_priority not in ('normal', 'high')
    then
        raise exception 'Invalid priority';
    end if;


    -- Retrieve and lock source report

    select current_status
    into v_report_status
    from public.maintenance_reports
    where report_id = p_report_id
    for update;  -- lock the selected row until the transaction finishes, prevent
    --simultaneous update from different admin

    if not found then
        raise exception 'Maintenance report not found';
    end if;

    if v_report_status <> 'pending' then
        raise exception 'Report must be pending';
    end if;


    -- Prevent duplicate WorkOrders

    if exists (
        select 1
        from public.work_orders
        where report_id = p_report_id
    ) then
        raise exception 'Report already has a WorkOrder';
    end if;


    -- Generate WorkOrder code

    v_code_number :=
        nextval(
            'tarfix_private.work_order_code_seq'
        )::text;

    v_work_order_code :=
        'WO-' || lpad(  -- concatenate wo- to lpad which add extra padding before value
            v_code_number,
            greatest(5, length(v_code_number)),
            '0'  -- padding with zero for extra space
        );


    -- Create WorkOrder

    insert into public.work_orders (
        work_order_code,
        report_id,
        instructions,
        priority,
        due_at,
        created_by,
        status
    )
    values (
        v_work_order_code,
        p_report_id,
        trim(p_instructions),
        p_priority,
        p_due_at,
        v_admin_id,
        'pending'
    )
    returning work_order_id into v_work_order_id;


    -- Synchronize reporter-facing priority

    update public.maintenance_reports
    set priority = p_priority
    where report_id = p_report_id;


    -- Record initial WorkOrder history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        v_work_order_id,
        null,
        'pending',
        v_admin_id,
        'WorkOrder created from maintenance report'
    );


    -- Return newly created WorkOrder UUID

    return v_work_order_id;

end;
$$;


-- 4. Restrict function execution

revoke all on function
    public.create_work_order_from_report(
        uuid, text, text, timestamptz
    )
from public, anon, authenticated;

grant execute on function
    public.create_work_order_from_report(
        uuid, text, text, timestamptz
    )
to authenticated;

commit;