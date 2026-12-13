

begin;

-- 1. Application access: match the inspected coursework grants.
do $$
declare
    t text;
begin
    foreach t in array array[
        'campuses','asset_categories','issue_categories','user_profiles',
        'locations','assets','technicians','maintenance_reports','maintenance_events',
        'work_orders','maintenance_records','work_order_history',
        'report_status_history','announcements','notifications'
    ] loop
        execute format('alter table public.%I disable row level security', t);
        execute format('grant select, insert, update, delete on public.%I to authenticated', t);
        execute format('grant all privileges on public.%I to service_role', t);
    end loop;
end;
$$;

grant select on public.campuses to anon;

-- 2. Retained cancellation safeguards (from original migrations).
create schema if not exists tarfix_private;
revoke all on schema tarfix_private from public, anon, authenticated;
grant usage on schema tarfix_private to authenticated;

create function tarfix_private.current_app_role()
returns text
language sql
stable
security definer
--Execute this function using the permissions of the function's owner, not the person calling the function.
set search_path = ''
as $$
    select app_role
    from public.user_profiles
    where user_id = (select auth.uid());
$$;

revoke all on function tarfix_private.current_app_role()
from public, anon, authenticated;

grant execute on function tarfix_private.current_app_role()
to authenticated;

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

-- 3. Private maintenance evidence bucket and minimal demo policies.
insert into storage.buckets (id, name, public)
values ('maintenance-evidence', 'maintenance-evidence', false);

create policy "Technicians can upload evidence"
on storage.objects
for insert
to authenticated
with check (
    bucket_id = 'maintenance-evidence'
    and (storage.foldername(name))[1] = auth.uid()::text
    and exists (
        select 1 from public.user_profiles
        where user_id = auth.uid() and app_role = 'technician'
    )
);

create policy "Admins can view evidence"
on storage.objects
for select
to authenticated
using (
    bucket_id = 'maintenance-evidence'
    and exists (
        select 1 from public.user_profiles
        where user_id = auth.uid() and app_role = 'admin'
    )
);

-- These policies are NOT a production security boundary because authenticated
-- users can modify user_profiles in the demo configuration above.

-- 4. Realtime: six subscribed application tables.
do $$
declare
    t text;
begin
    foreach t in array array[
    'maintenance_reports',
    'work_orders',
    'technicians',
    'announcements',
    'notifications',
    'maintenance_events'
] loop
        if not exists (
            select 1 from pg_publication_tables
            where pubname = 'supabase_realtime'
              and schemaname = 'public' and tablename = t
        ) then
            execute format('alter publication supabase_realtime add table public.%I', t);
        end if;
    end loop;
end;
$$;

commit;
