begin;

create function public.approve_technician(
    p_user_id uuid,
    p_specialization text,
    p_employment_type text,
    p_contact_info text default null,
    p_company_name text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_current_role text;
    v_technician_id uuid;
begin

    if auth.uid() is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;

    select app_role
    into v_current_role
    from public.user_profiles
    where user_id = p_user_id
    for update;

    if not found then
        raise exception 'User profile not found';
    end if;

    if v_current_role <> 'reporter' then
        raise exception 'Only reporter accounts can be approved';
    end if;

    update public.user_profiles
    set app_role = 'technician'
    where user_id = p_user_id;

    v_technician_id := public.register_technician(
        p_user_id,
        p_specialization,
        p_employment_type,
        p_contact_info,
        p_company_name
    );

    return v_technician_id;

end;
$$;

revoke all on function
    public.approve_technician(uuid, text, text, text, text)
from public, anon, authenticated;

grant execute on function
    public.approve_technician(uuid, text, text, text, text)
to authenticated;

commit;