begin;

grant select on public.user_profiles  --Allow authenticated users to retrieve profiles
to authenticated;  --Applies to logged-in users

create policy "Users can read their own profile"  --Define an RLS access rule
on public.user_profiles
for select   --Applies to read operations only
to authenticated  --	Applies to logged-in users
using ((select auth.uid()) = user_id);   --Allows access only to their own profile

commit;