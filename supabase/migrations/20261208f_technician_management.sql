begin;

-- 1. Register technician

create function public.register_technician(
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
    v_technician_id uuid;
begin

    if auth.uid() is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;

    if p_specialization is null
        or trim(p_specialization) = ''
    then
        raise exception 'Specialization is required';
    end if;

    if p_employment_type is null
        or p_employment_type not in ('internal', 'external')
    then
        raise exception 'Invalid employment type';
    end if;

    if not exists (
        select 1
        from public.user_profiles
        where user_id = p_user_id
        and app_role = 'technician'
    ) then
        raise exception 'Valid technician account required';
    end if;

    if exists (
        select 1
        from public.technicians
        where user_id = p_user_id
    ) then
        raise exception 'Technician already registered';
    end if;

    insert into public.technicians (
        user_id,
        specialization,
        employment_type,
        contact_info,
        company_name,
        is_active
    )
    values (
        p_user_id,
        trim(p_specialization),
        p_employment_type,
        nullif(trim(p_contact_info), ''),
        case
            when p_employment_type = 'external'
            then nullif(trim(p_company_name), '')
            else null
        end,
        true
    )
    returning technician_id into v_technician_id;

    return v_technician_id;

end;
$$;


-- 2. Update technician details

create function public.update_technician(
    p_technician_id uuid,
    p_specialization text,
    p_employment_type text,
    p_contact_info text default null,
    p_company_name text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin

    if auth.uid() is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;

    if p_specialization is null
        or trim(p_specialization) = ''
    then
        raise exception 'Specialization is required';
    end if;

    if p_employment_type is null
        or p_employment_type not in ('internal', 'external')
    then
        raise exception 'Invalid employment type';
    end if;

    update public.technicians
    set
        specialization = trim(p_specialization),
        employment_type = p_employment_type,
        contact_info = nullif(trim(p_contact_info), ''),
        company_name = case
            when p_employment_type = 'external'
            then nullif(trim(p_company_name), '')
            else null
        end
    where technician_id = p_technician_id;

    if not found then
        raise exception 'Technician not found';
    end if;

end;
$$;


-- 3. Deactivate or reactivate technician

create function public.set_technician_active(
    p_technician_id uuid,
    p_is_active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_current_active boolean;
    v_user_id uuid;
begin

    if auth.uid() is null
        or tarfix_private.current_app_role()
            is distinct from 'admin'
    then
        raise exception 'Administrator access required';
    end if;

    if p_is_active is null then
        raise exception 'Active status is required';
    end if;

    select is_active, user_id
    into v_current_active, v_user_id
    from public.technicians
    where technician_id = p_technician_id
    for update;

    if not found then
        raise exception 'Technician not found';
    end if;

    if v_current_active = p_is_active then
        return;
    end if;

    if p_is_active = false then

        if exists (
            select 1
            from public.work_orders
            where technician_id = p_technician_id
            and status not in ('closed', 'cancelled')
        ) then
            raise exception
                'Technician has outstanding WorkOrders';
        end if;

    else

        if not exists (
            select 1
            from public.user_profiles
            where user_id = v_user_id
            and app_role = 'technician'
        ) then
            raise exception 'Invalid technician account';
        end if;

    end if;

    update public.technicians
    set is_active = p_is_active
    where technician_id = p_technician_id;

end;
$$;


-- 4. Restrict function execution

revoke all on function
    public.register_technician(uuid, text, text, text, text)
from public, anon, authenticated;

grant execute on function
    public.register_technician(uuid, text, text, text, text)
to authenticated;


revoke all on function
    public.update_technician(uuid, text, text, text, text)
from public, anon, authenticated;

grant execute on function
    public.update_technician(uuid, text, text, text, text)
to authenticated;


revoke all on function
    public.set_technician_active(uuid, boolean)
from public, anon, authenticated;

grant execute on function
    public.set_technician_active(uuid, boolean)
to authenticated;

commit;