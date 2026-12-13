begin;

-- grant select vs rls:
-- grant select = postgreSQL database level permission to access a table
-- rls (row level policy) = app level permision to differentiate app role(defined in app)

-- 1. Create a private schema for authorization functions

create schema if not exists tarfix_private;

revoke all on schema tarfix_private
from public, anon, authenticated;

grant usage on schema tarfix_private
to authenticated;


-- 2. Create a shared role-checking function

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


-- 3. Grant SELECT permissions

grant select on
    public.maintenance_reports,
    public.campuses,
    public.locations,
    public.assets,
    public.asset_categories,
    public.issue_categories
to authenticated;


-- 4. Administrator report access

create policy "Admins can read maintenance reports"
on public.maintenance_reports
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 5. Administrator campus access

create policy "Admins can read campuses"
on public.campuses
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 6. Administrator location access

create policy "Admins can read locations"
on public.locations
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 7. Administrator asset access

create policy "Admins can read assets"
on public.assets
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 8. Administrator asset category access

create policy "Admins can read asset categories"
on public.asset_categories
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 9. Administrator issue category access

create policy "Admins can read issue categories"
on public.issue_categories
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
);


-- 10. Administrator access to reporter profiles

create policy "Admins can read reporter profiles"
on public.user_profiles
for select
to authenticated
using (
    (select tarfix_private.current_app_role()) = 'admin'
    and app_role = 'reporter'
);

commit;