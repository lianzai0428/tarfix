-- TARFix: Phase 2 - Shared Auth RLS policies (M1)
do $$
begin
  -- Allow authenticated users to insert their own profile, restricted to the 'reporter' role
  grant insert, update on public.user_profiles to authenticated;

  create policy "Reporters can insert own profile"
  on public.user_profiles
  for insert
  to authenticated
  with check (
    (select auth.uid()) = user_id
    and app_role = 'reporter'
  );

  -- Allow users to update their own profile without modifying app_role
  create policy "Users can update own profile without changing role"
  on public.user_profiles
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id
    and app_role = (
      select up.app_role from public.user_profiles up
      where up.user_id = (select auth.uid())
    )
  );

  -- Allow anon and authenticated users to read active campuses for registration
  grant select on public.campuses to anon, authenticated;

  create policy "Anyone can read active campuses"
  on public.campuses
  for select
  to anon, authenticated
  using (status = 'active');
end;
$$;