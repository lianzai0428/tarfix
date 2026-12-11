begin;

alter table public.user_profiles
add constraint reporter_campus_required
check (
    app_role <> 'reporter'
    or campus_id is not null
);

commit;