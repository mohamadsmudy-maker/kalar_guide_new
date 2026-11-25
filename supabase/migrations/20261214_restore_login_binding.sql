-- 38) Restore session binding in app_login.
--
-- Production's app_login had been replaced by the older body from
-- 20261107_secure_login.sql (no app_sessions insert). Phone/password logins
-- then had no server session: the app showed the user as admin, but RLS saw
-- a guest. Inserts failed with 42501 and updates silently changed 0 rows.
-- This re-creates the 20261108 body (identical) so the binding is back.

create or replace function public.app_login(p_phone text, p_password text)
returns table (id text, name text, phone text, role text, is_approved boolean, store_id text)
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  u    public.app_users%rowtype;
  ok   boolean := false;
  salt text := coalesce(current_setting('app.password_salt', true), '');
begin
  if p_phone is null or p_password is null or length(p_password) = 0 then
    return;
  end if;

  select * into u from public.app_users a where a.phone = p_phone limit 1;
  if not found or u.password is null or u.password = '' then
    perform pg_sleep(0.3);
    return;
  end if;

  if u.password like '$2%' and length(u.password) = 60 then
    ok := extensions.crypt(p_password, u.password) = u.password;
  elsif length(u.password) = 64 and salt <> '' then
    ok := encode(extensions.digest(salt || p_password || salt, 'sha256'), 'hex') = u.password;
  else
    ok := u.password = p_password;
  end if;

  if not ok then
    perform pg_sleep(0.3);
    return;
  end if;

  if not (u.password like '$2%' and length(u.password) = 60) then
    update public.app_users
       set password = extensions.crypt(p_password, extensions.gen_salt('bf', 12))
     where app_users.id = u.id;
  end if;

  -- 🔐 bind this device's Supabase session to the user.
  -- Unapproved vendors are bound as plain customers.
  if auth.uid() is not null then
    insert into public.app_sessions (auth_uid, user_id, phone, role, store_id)
    values (auth.uid(), u.id::text, u.phone::text,
            case when u.role in ('vendor', 'department') and not coalesce(u.is_approved, false)
                 then 'customer'
                 when u.role = 'vendor_pending' then 'customer'
                 else coalesce(u.role, 'customer') end,
            u.store_id::text)
    on conflict (auth_uid) do update
      set user_id = excluded.user_id, phone = excluded.phone, role = excluded.role,
          store_id = excluded.store_id, created_at = now();
  end if;

  return query select u.id::text, u.name::text, u.phone::text, u.role::text,
                      coalesce(u.is_approved, false), u.store_id::text;
end;
$$;

grant execute on function public.app_login(text, text) to anon, authenticated;
