-- TARFix: Consolidated initial schema (15 application tables).
-- Fresh Supabase project only; not an upgrade for an existing database.
-- Includes structural changes from technician reassignment and source lifecycle.
-- Access policies, Storage, Realtime and cancellation triggers are separate.
-- Secure starting point: client access is blocked until configured.

begin;

-- 1. Campuses (M2)
create table public.campuses (
    campus_id uuid primary key default gen_random_uuid(),
    campus_name text not null unique,
    address text,
    status text not null default 'active' check (status in ('active','inactive'))
);

-- 2. Asset categories (M2)
create table public.asset_categories (
    asset_category_id uuid primary key default gen_random_uuid(),
    name text not null unique,
    description text
);

-- 3. Issue categories (M1)
create table public.issue_categories (
    issue_category_id uuid primary key default gen_random_uuid(),
    name text not null unique,
    description text
);

-- 4. Profiles (M1/shared). Never store passwords here.
-- Restrict physical user deletion to preserve maintenance attribution.
-- Provision privileged accounts via trusted administration, never client input.
create table public.user_profiles (
    user_id uuid primary key references auth.users(id) on delete restrict,
    full_name text not null,
    email text not null,
    app_role text not null default 'reporter'
        check (app_role in ('reporter','admin','technician')),
    affiliation text check (affiliation in ('student','staff','external')),
    campus_id uuid references public.campuses(campus_id),
    created_at timestamptz not null default now()
);

-- 5. Locations (M2): parent must belong to same campus.
-- Parent type and cycle checks are deferred to the resource service/policies.
create table public.locations (
    location_id uuid primary key default gen_random_uuid(),
    campus_id uuid not null references public.campuses(campus_id),
    parent_location_id uuid,
    name text not null,
    location_type text not null check (location_type in ('building','floor','room')),
    status text not null default 'active' check (status in ('active','inactive')),
    unique (location_id, campus_id),
    foreign key (parent_location_id, campus_id)
        references public.locations(location_id, campus_id),
    check ((location_type = 'building' and parent_location_id is null)
        or (location_type in ('floor','room') and parent_location_id is not null)),
    check (parent_location_id is distinct from location_id)
);

-- 6. Assets (M2)
create table public.assets (
    asset_id uuid primary key default gen_random_uuid(),
    asset_code text not null unique,
    asset_name text not null,
    asset_category_id uuid not null references public.asset_categories(asset_category_id),
    location_id uuid not null references public.locations(location_id),
    condition text not null default 'good' check (condition in ('good','fair','poor')),
    lifecycle_status text not null default 'registered'
        check (lifecycle_status in ('registered','active','under_maintenance','retired')),
    is_deleted boolean not null default false,
    registered_at timestamptz not null default now()
);

-- 7. Technicians (M3): operational profile links to an auth-backed profile.
-- The authorized provisioning process must verify the linked application role.
create table public.technicians (
    technician_id uuid primary key default gen_random_uuid(),
    user_id uuid not null unique references public.user_profiles(user_id),
    specialization text not null,
    contact_info text,
    employment_type text not null check (employment_type in ('internal','external')),
    company_name text,
    is_active boolean not null default true,
    created_at timestamptz not null default now()
);

-- 8. Maintenance reports (M1 creates; M3 manages administrative state).
-- Validate matching asset/location at submission; retain original report location.
-- Priority is a reporter-facing copy after a work order exists.
create table public.maintenance_reports (
    report_id uuid primary key default gen_random_uuid(),
    report_code text not null unique,
    reporter_id uuid not null references public.user_profiles(user_id),
    location_id uuid not null references public.locations(location_id),
    asset_id uuid references public.assets(asset_id),
    issue_category_id uuid not null references public.issue_categories(issue_category_id),
    title text not null,
    description text not null,
    priority text not null default 'normal' check (priority in ('normal','high')),
    current_status text not null default 'pending'
        check (current_status in ('pending','rejected','in_progress','resolved','reopened','closed','cancelled')),
    reported_at timestamptz not null default now(),
    resolved_at timestamptz
);

-- 9. Maintenance events (M2): planned timeframe, not execution completion.
create table public.maintenance_events (
    event_id uuid primary key default gen_random_uuid(),
    title text not null,
    event_category text not null,
    location_id uuid not null references public.locations(location_id),
    start_at timestamptz not null,
    end_at timestamptz not null,
    status text not null default 'scheduled'
        check (status in ('scheduled','ongoing','ended','cancelled')),
    created_by uuid not null references public.user_profiles(user_id),
    check (end_at >= start_at)
);

-- 10. Work orders (M3): exactly one source, at most one active job per source.
create table public.work_orders (
    work_order_id uuid primary key default gen_random_uuid(),
    work_order_code text not null unique,
    report_id uuid references public.maintenance_reports(report_id),
    event_id uuid references public.maintenance_events(event_id),
    instructions text not null,
    priority text not null default 'normal' check (priority in ('normal','high')),
    technician_id uuid references public.technicians(technician_id),
    status text not null default 'pending'
        check (status in ('pending','assigned','in_progress','awaiting_verification','closed','cancelled')),
    due_at timestamptz,
    created_by uuid not null references public.user_profiles(user_id),
    created_at timestamptz not null default now(),
    started_at timestamptz,
    completed_at timestamptz,
    constraint work_order_exactly_one_source check (
        (report_id is not null and event_id is null)
        or (report_id is null and event_id is not null)
    ),
    constraint work_order_assignment_required check (
        status not in ('assigned','in_progress','awaiting_verification','closed')
        or technician_id is not null
    ),
    check (started_at is null or started_at >= created_at),
    check (completed_at is null or (started_at is not null and completed_at >= started_at)),
    check (status <> 'closed' or completed_at is not null)
);

-- 11. Maintenance records (M3): one work order may have many attempts.
create table public.maintenance_records (
    maintenance_record_id uuid primary key default gen_random_uuid(),
    work_order_id uuid not null references public.work_orders(work_order_id),
    technician_id uuid not null references public.technicians(technician_id),
    findings text not null,
    fault_cause text,
    action_taken text not null,
    outcome text not null check (outcome in ('completed','partially_completed','replacement_required','unable_to_complete')),
    evidence_path text,
    recorded_at timestamptz not null default now()
);

-- 12. Work-order status history (M3)
create table public.work_order_history (
    history_id uuid primary key default gen_random_uuid(),
    work_order_id uuid not null references public.work_orders(work_order_id),
    old_status text check (old_status in ('pending','assigned','in_progress','awaiting_verification','closed','cancelled')),
    new_status text not null check (new_status in ('pending','assigned','in_progress','awaiting_verification','closed','cancelled')),
    changed_by uuid not null references public.user_profiles(user_id),
    note text,
    changed_at timestamptz not null default now(),
    old_technician_id uuid references public.technicians(technician_id),
    new_technician_id uuid references public.technicians(technician_id),
    constraint work_order_history_valid_change check (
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
    )
);

-- 13. Reporter-facing status history (M3 writes; M1 displays)
create table public.report_status_history (
    history_id uuid primary key default gen_random_uuid(),
    report_id uuid not null references public.maintenance_reports(report_id),
    old_status text check (old_status in ('pending','rejected','in_progress','resolved','reopened','closed','cancelled')),
    new_status text not null check (new_status in ('pending','rejected','in_progress','resolved','reopened','closed','cancelled')),
    changed_by uuid not null references public.user_profiles(user_id),
    note text,
    changed_at timestamptz not null default now(),
    check (old_status is distinct from new_status)
);

-- 14. Announcements (M3): campus or all audience.
-- target_id references campus only; null for 'all'.
create table public.announcements (
    announcement_id uuid primary key default gen_random_uuid(),
    title text not null,
    message text not null,
    category text not null,
    event_id uuid references public.maintenance_events(event_id),
    target_type text not null check (target_type in ('campus','all')),
    target_id uuid references public.campuses(campus_id),
    published_at timestamptz not null default now(),
    created_by uuid not null references public.user_profiles(user_id),
    check ((target_type = 'campus' and target_id is not null)
        or (target_type = 'all' and target_id is null))
);

-- 15. Notifications (M3 generates; M1/M3 recipient interfaces)
-- Either source can be null. If both are supplied, later notification operations
-- must verify that the work order belongs to the referenced report.
create table public.notifications (
    notification_id uuid primary key default gen_random_uuid(),
    user_id uuid not null references public.user_profiles(user_id),
    report_id uuid references public.maintenance_reports(report_id),
    work_order_id uuid references public.work_orders(work_order_id),
    title text not null,
    message text not null,
    is_read boolean not null default false,
    created_at timestamptz not null default now()
);

-- Common lookup indexes (foreign keys are not automatically indexed in PG).
create index locations_campus_idx on public.locations(campus_id);
create index locations_parent_idx on public.locations(parent_location_id);
create index assets_location_idx on public.assets(location_id);
create index assets_category_idx on public.assets(asset_category_id);
create index reports_reporter_idx on public.maintenance_reports(reporter_id, reported_at desc);
create index reports_location_idx on public.maintenance_reports(location_id);
create index reports_asset_idx on public.maintenance_reports(asset_id);
create index reports_status_idx on public.maintenance_reports(current_status, reported_at);
create index events_location_idx on public.maintenance_events(location_id, start_at);
create index work_orders_technician_idx on public.work_orders(technician_id, status);
create index work_orders_due_idx on public.work_orders(due_at) where status not in ('closed','cancelled');
create index maintenance_records_order_idx on public.maintenance_records(work_order_id, recorded_at);
create index work_order_history_order_idx on public.work_order_history(work_order_id, changed_at);
create index report_history_report_idx on public.report_status_history(report_id, changed_at);
create index announcements_target_idx on public.announcements(target_type, target_id, published_at);
create index notifications_recipient_idx on public.notifications(user_id, is_read, created_at desc);


-- Allow multiple historical WorkOrders but only one active order per source.
create unique index work_orders_one_active_report_idx
on public.work_orders(report_id)
where report_id is not null
  and status in ('pending','assigned','in_progress','awaiting_verification');

create unique index work_orders_one_active_event_idx
on public.work_orders(event_id)
where event_id is not null
  and status in ('pending','assigned','in_progress','awaiting_verification');

create index work_orders_report_history_idx
on public.work_orders(report_id, created_at desc);

create index work_orders_event_history_idx
on public.work_orders(event_id, created_at desc);

-- Secure starting point: no direct API access until access is configured.
-- RLS is enabled on every application table, with no permissive policies.
-- Do not disable RLS to make early tests pass; use SQL Editor for seeding,
-- then add least-privilege grants and policies for app use.
do $$
declare
    t text;
begin
    foreach t in array array[  -- table name 
        'campuses','asset_categories','issue_categories','user_profiles',
        'locations','assets','technicians','maintenance_reports','maintenance_events',
        'work_orders','maintenance_records','work_order_history',
        'report_status_history','announcements','notifications'
    ] loop
        execute format('alter table public.%I enable row level security', t);
        execute format('revoke all on table public.%I from public, anon, authenticated', t);
    end loop;
end;
$$;

-- Separately configure application access, cancellation triggers, private Storage
-- and Realtime. Application workflows remain in Dart.
commit;
