-- TARFix: Phase 2 - Reporting module (M1) RLS policies and grants
begin;

-- 1. Lookup tables: allow authenticated users to read active reference data
grant select on public.issue_categories to authenticated;
create policy "Authenticated users can read issue categories"
on public.issue_categories
for select
to authenticated
using (true);

grant select on public.asset_categories to authenticated;
create policy "Authenticated users can read asset categories"
on public.asset_categories
for select
to authenticated
using (true);

grant select on public.locations to authenticated;
create policy "Authenticated users can read active locations"
on public.locations
for select
to authenticated
using (status = 'active');

grant select on public.assets to authenticated;
create policy "Authenticated users can read non-deleted assets"
on public.assets
for select
to authenticated
using (is_deleted = false);

-- 2. Maintenance reports: reporters can create, view, and cancel/reopen own reports
grant select, insert, update on public.maintenance_reports to authenticated;

create policy "Reporters can view own reports"
on public.maintenance_reports
for select
to authenticated
using ((select auth.uid()) = reporter_id);

create policy "Reporters can submit own reports"
on public.maintenance_reports
for insert
to authenticated
with check (
  (select auth.uid()) = reporter_id
  and current_status = 'pending'
  and priority = 'normal'
);

create policy "Reporters can update or cancel/reopen own reports"
on public.maintenance_reports
for update
to authenticated
using (
  (select auth.uid()) = reporter_id
  and current_status in ('pending', 'resolved')
)
with check (
  (select auth.uid()) = reporter_id
  and current_status in ('pending', 'cancelled', 'reopened')
);

-- 3. Report status history: reporters can view own history and log cancel/reopen actions
grant select, insert on public.report_status_history to authenticated;

create policy "Reporters can view own report status history"
on public.report_status_history
for select
to authenticated
using (
  exists (
    select 1 from public.maintenance_reports mr
    where mr.report_id = report_status_history.report_id
      and mr.reporter_id = (select auth.uid())
  )
);

create policy "Reporters can insert cancel or reopen history"
on public.report_status_history
for insert
to authenticated
with check (
  (select auth.uid()) = changed_by
  and new_status in ('cancelled', 'reopened')
  and exists (
    select 1 from public.maintenance_reports mr
    where mr.report_id = report_status_history.report_id
      and mr.reporter_id = (select auth.uid())
  )
);

-- 4. Notifications & Announcements: reporter read/mark-read access
grant select, update on public.notifications to authenticated;

create policy "Users can view own notifications"
on public.notifications
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can mark own notifications as read"
on public.notifications
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

grant select on public.announcements to authenticated;

create policy "Users can view relevant announcements"
on public.announcements
for select
to authenticated
using (
  target_type = 'all'
  or target_id = (
    select up.campus_id from public.user_profiles up
    where up.user_id = (select auth.uid())
  )
);

commit;