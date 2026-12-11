begin;

alter table public.work_orders
drop constraint work_orders_report_id_key,
drop constraint work_orders_event_id_key;


-- Only one active WorkOrder per report

create unique index work_orders_one_active_report_idx
on public.work_orders (report_id)
where report_id is not null
and status in (
    'pending',
    'assigned',
    'in_progress',
    'awaiting_verification'
);


-- Only one active WorkOrder per event
-- unique index
create unique index work_orders_one_active_event_idx
on public.work_orders (event_id)
where event_id is not null
and status in (
    'pending',
    'assigned',
    'in_progress',
    'awaiting_verification'
);


-- Support historical WorkOrder retrieval

create index work_orders_report_history_idx
on public.work_orders (report_id, created_at desc);

create index work_orders_event_history_idx
on public.work_orders (event_id, created_at desc);

--

create function tarfix_private.create_work_order_for_source(
    p_report_id uuid,
    p_event_id uuid,
    p_instructions text,
    p_priority text,
    p_due_at timestamptz
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_user_id uuid;
    v_source_status text;
    v_event_end timestamptz;

    v_order_id uuid;
    v_order_code text;
    v_sequence bigint;

begin

    v_user_id := auth.uid();

    if v_user_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;


    -- Validate exactly one source

    if (p_report_id is null) = (p_event_id is null) then
        raise exception 'Exactly one source is required';
    end if;


    -- Validate inputs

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

    if p_due_at is not null and p_due_at < now() then
        raise exception 'Deadline cannot be in the past';
    end if;


    -- Validate report source

    if p_report_id is not null then

        select current_status
        into v_source_status
        from public.maintenance_reports
        where report_id = p_report_id
        for update;

        if not found then
            raise exception 'Maintenance report not found';
        end if;

        if v_source_status not in (
            'pending',
            'reopened',
            'in_progress'
        ) then
            raise exception 'Invalid report status for WorkOrder creation';
        end if;

        -- An in-progress report can receive a replacement job
        -- after a previous job has been cancelled.

        if v_source_status = 'in_progress'
            and not exists (
                select 1
                from public.work_orders
                where report_id = p_report_id
                and status = 'cancelled'
            )
        then
            raise exception 'No cancelled WorkOrder to replace';
        end if;

    end if;


    -- Validate event source

    if p_event_id is not null then

        select status, end_at
        into v_source_status, v_event_end
        from public.maintenance_events
        where event_id = p_event_id
        for update;

        if not found then
            raise exception 'Maintenance event not found';
        end if;

        if v_source_status not in ('scheduled', 'ongoing')
            or v_event_end <= now()
        then
            raise exception 'Event is not eligible for maintenance';
        end if;

    end if;


    -- Block duplicate ACTIVE WorkOrders only

    if exists (
        select 1
        from public.work_orders wo
        where (
            wo.report_id = p_report_id
            or wo.event_id = p_event_id
        )
        and wo.status in (
            'pending',
            'assigned',
            'in_progress',
            'awaiting_verification'
        )
    ) then
        raise exception 'Source already has an active WorkOrder';
    end if;


    -- Generate WorkOrder code

    v_sequence :=
        nextval('tarfix_private.work_order_code_seq');

    v_order_code :=
        'WO-' || lpad(
            v_sequence::text,
            greatest(5, length(v_sequence::text)),
            '0'
        );


    -- Create new WorkOrder

    insert into public.work_orders (
        work_order_code,
        report_id,
        event_id,
        instructions,
        priority,
        due_at,
        created_by
    )
    values (
        v_order_code,
        p_report_id,
        p_event_id,
        trim(p_instructions),
        p_priority,
        p_due_at,
        v_user_id
    )
    returning work_order_id into v_order_id;


    -- Synchronize reporter-facing priority

    if p_report_id is not null then

        update public.maintenance_reports
        set priority = p_priority
        where report_id = p_report_id;

    end if;


    -- Initial WorkOrder history

    insert into public.work_order_history (
        work_order_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        v_order_id,
        null,
        'pending',
        v_user_id,
        'WorkOrder created'
    );

    return v_order_id;

end;
$$;


revoke all on function
    tarfix_private.create_work_order_for_source(
        uuid, uuid, text, text, timestamptz
    )
from public, anon, authenticated;

-- replace logic with private function called from public

create or replace function public.create_work_order_from_report(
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
begin

    return tarfix_private.create_work_order_for_source(
        p_report_id,
        null,
        p_instructions,
        p_priority,
        p_due_at
    );

end;
$$;


create or replace function public.create_work_order_from_event(
    p_event_id uuid,
    p_instructions text,
    p_priority text default 'normal',
    p_due_at timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
begin

    return tarfix_private.create_work_order_for_source(
        null,
        p_event_id,
        p_instructions,
        p_priority,
        p_due_at
    );

end;
$$;



-- replace work order cancellation logic
create or replace function public.cancel_work_order(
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
    v_technician_user_id uuid;
    v_reporter_id uuid;

begin

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;

    if p_reason is null or trim(p_reason) = '' then
        raise exception 'Cancellation reason is required';
    end if;


    -- Lock WorkOrder

    select *
    into v_order
    from public.work_orders
    where work_order_id = p_work_order_id
    for update;

    if not found then
        raise exception 'WorkOrder not found';
    end if;

    if v_order.status not in (
        'pending',
        'assigned',
        'in_progress',
        'awaiting_verification'
    ) then
        raise exception 'WorkOrder cannot be cancelled in its current status';
    end if;


    -- Cancel ONLY the WorkOrder

    update public.work_orders
    set
        status = 'cancelled',
        completed_at = null
    where work_order_id = p_work_order_id;


    -- Record cancellation history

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


    -- Notify assigned Technician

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


    -- Inform Reporter that the maintenance plan has changed

    if v_order.report_id is not null then

        select reporter_id
        into v_reporter_id
        from public.maintenance_reports
        where report_id = v_order.report_id;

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
            'Maintenance plan updated',
            'The current maintenance job has been cancelled. '
                || 'Your report remains open.'
        );

    end if;

end;
$$;





create function tarfix_private.guard_source_cancellation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin

    -- MaintenanceReport cancellation

    if tg_table_name = 'maintenance_reports' then

        if old.current_status not in (
            'pending', 'in_progress', 'reopened'
        ) then
            raise exception 'Report cannot be cancelled in its current status';
        end if;

        if exists (
            select 1
            from public.work_orders
            where report_id = old.report_id
            and status in (
                'pending',
                'assigned',
                'in_progress',
                'awaiting_verification'
            )
        ) then
            raise exception 'Cancel the active WorkOrder first';
        end if;


        -- Preserve Reporter withdrawal restrictions

        if auth.uid() is not null then

            if tarfix_private.current_app_role() = 'reporter' then

                if old.reporter_id is distinct from auth.uid()
                    or old.current_status <> 'pending'
                    or exists (
                        select 1
                        from public.work_orders
                        where report_id = old.report_id
                    )
                then
                    raise exception 'Reporter cannot cancel this report';
                end if;

            elsif tarfix_private.current_app_role()
                is distinct from 'admin'
            then
                raise exception 'Cancellation is not authorized';
            end if;

        end if;

    end if;


    -- MaintenanceEvent cancellation

    if tg_table_name = 'maintenance_events' then

        if old.status not in ('scheduled', 'ongoing') then
            raise exception 'Event cannot be cancelled in its current status';
        end if;

        if auth.uid() is not null
            and tarfix_private.current_app_role()
                is distinct from 'admin'
        then
            raise exception 'Administrator access required';
        end if;

        if exists (
            select 1
            from public.work_orders
            where event_id = old.event_id
            and status in (
                'pending',
                'assigned',
                'in_progress',
                'awaiting_verification'
            )
        ) then
            raise exception 'Cancel the active WorkOrder first';
        end if;

    end if;

    return new;

end;
$$;


revoke all on function
    tarfix_private.guard_source_cancellation()
from public, anon, authenticated;


create trigger guard_report_cancellation
before update of current_status
on public.maintenance_reports
for each row
when (
    old.current_status is distinct from new.current_status
    and new.current_status = 'cancelled'
)
execute function tarfix_private.guard_source_cancellation();


create trigger guard_event_cancellation
before update of status
on public.maintenance_events
for each row
when (
    old.status is distinct from new.status
    and new.status = 'cancelled'
)
execute function tarfix_private.guard_source_cancellation();



--2.3.9 reopening logic
create function tarfix_private.admin_report_transition(
    p_report_id uuid,
    p_target_status text,
    p_note text
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
    v_admin_id uuid;
    v_report public.maintenance_reports%rowtype;
    v_note text;
    v_title text;
    v_message text;

begin

    v_admin_id := auth.uid();

    if v_admin_id is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;

    v_note := nullif(trim(p_note), '');


    -- Lock MaintenanceReport

    select *
    into v_report
    from public.maintenance_reports
    where report_id = p_report_id
    for update;

    if not found then
        raise exception 'Maintenance report not found';
    end if;


    -- No active WorkOrder may remain

    if exists (
        select 1
        from public.work_orders
        where report_id = p_report_id
        and status in (
            'pending',
            'assigned',
            'in_progress',
            'awaiting_verification'
        )
    ) then
        raise exception 'Report still has an active WorkOrder';
    end if;


    -- Validate reopening or final closure

    if p_target_status in ('reopened', 'closed') then

        if v_report.current_status <> 'resolved' then
            raise exception 'Maintenance report must be resolved';
        end if;

        if not exists (
            select 1
            from public.work_orders
            where report_id = p_report_id
            and status = 'closed'
        ) then
            raise exception 'No verified WorkOrder found';
        end if;

    end if;


    -- Determine transition

    if p_target_status = 'reopened' then

        if v_note is null then
            raise exception 'Reopening reason is required';
        end if;

        v_title := 'Maintenance report reopened';

        v_message :=
            'Your report has been reopened for further maintenance.';

    elsif p_target_status = 'closed' then

        v_note := coalesce(
            v_note,
            'Administrator finalized maintenance report'
        );

        v_title := 'Maintenance report closed';

        v_message :=
            'Your maintenance report has been officially closed.';

    elsif p_target_status = 'cancelled' then

        if v_report.current_status not in (
            'pending', 'in_progress', 'reopened'
        ) then
            raise exception 'Report cannot be cancelled in its current status';
        end if;

        if v_note is null then
            raise exception 'Cancellation reason is required';
        end if;

        v_title := 'Maintenance report cancelled';

        v_message := 'Cancellation reason: ' || v_note;

    else
        raise exception 'Invalid report transition';
    end if;


    -- Update report only

    update public.maintenance_reports
    set
        current_status = p_target_status,

        resolved_at = case
            when p_target_status = 'closed'
                then resolved_at
            else null
        end

    where report_id = p_report_id;


    -- Record report status history

    insert into public.report_status_history (
        report_id,
        old_status,
        new_status,
        changed_by,
        note
    )
    values (
        p_report_id,
        v_report.current_status,
        p_target_status,
        v_admin_id,
        v_note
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
        v_title,
        v_message
    );

end;
$$;


revoke all on function
    tarfix_private.admin_report_transition(uuid, text, text)
from public, anon, authenticated;


create or replace function public.reopen_maintenance_report(
    p_report_id uuid,
    p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin

    perform tarfix_private.admin_report_transition(
        p_report_id,
        'reopened',
        p_reason
    );

end;
$$;


create or replace function public.close_maintenance_report(
    p_report_id uuid,
    p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin

    perform tarfix_private.admin_report_transition(
        p_report_id,
        'closed',
        p_note
    );

end;
$$;


create function public.admin_cancel_maintenance_report(
    p_report_id uuid,
    p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin

    perform tarfix_private.admin_report_transition(
        p_report_id,
        'cancelled',
        p_reason
    );

end;
$$;

revoke all on function
    public.create_work_order_from_report(
        uuid, text, text, timestamptz
    ),
    public.create_work_order_from_event(
        uuid, text, text, timestamptz
    ),
    public.cancel_work_order(uuid, text),
    public.reopen_maintenance_report(uuid, text),
    public.close_maintenance_report(uuid, text),
    public.admin_cancel_maintenance_report(uuid, text)
from public, anon, authenticated;


grant execute on function
    public.create_work_order_from_report(
        uuid, text, text, timestamptz
    ),
    public.create_work_order_from_event(
        uuid, text, text, timestamptz
    ),
    public.cancel_work_order(uuid, text),
    public.reopen_maintenance_report(uuid, text),
    public.close_maintenance_report(uuid, text),
    public.admin_cancel_maintenance_report(uuid, text)
to authenticated;

commit;


--A report can remain in_progress even when its previous WorkOrder has been cancelled and no replacement job has been created. Flutter can display a more descriptive label such as Awaiting Further Maintenance.
-- Historical cancelled and closed WorkOrders are terminal. They are never reactivated.
-- Cancelling an unsuccessful repair job does not automatically change the asset condition or retire the asset. M2 still owns those decisions.
-- Previously cancelled test reports and events from migration m are not automatically restored by this migration.
-- The new trigger is intentional and must not be confused with duplicate history or notification triggers during future audits.