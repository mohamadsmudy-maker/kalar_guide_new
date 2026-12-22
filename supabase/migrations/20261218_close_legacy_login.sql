-- ═══════════════════════════════════════════════════════════════════
-- 🔐 Kalar Guide — close the old login functions + limit password guessing
-- ═══════════════════════════════════════════════════════════════════
-- Versions of the app before app_login() checked passwords on the phone. The
-- functions they used were still callable by anyone holding the public key:
--   upgrade_user_password  → set ANY account's password (admin takeover)
--   get_user_for_login     → returned the bcrypt hash for a phone number
--   verify_login, register_vendor_account, *_dukan_*  → same family
-- The http extension also let anyone make the server send web requests.
-- The current app uses none of these. Safe to run more than once.
-- ═══════════════════════════════════════════════════════════════════

drop function if exists public.upgrade_user_password(text, text);
drop function if exists public.upgrade_dukan_password(text, text);
drop function if exists public.get_user_for_login(text);
drop function if exists public.get_dukan_for_login(text);
drop function if exists public.verify_login(text, text);
drop function if exists public.register_vendor_account(text, text, text, text);
drop function if exists public.hash_password(text);

-- its only user was translate_to_en (unfinished, placeholder key)
drop function if exists public.translate_to_en(text);
drop extension if exists http;

-- ── password guessing ──────────────────────────────────────────────
-- Failed attempts are counted per key («phone» or «vc:<store>» or «pw:<user>»)
-- and caller IP. The per-key ceiling catches guessing from many addresses.
create table if not exists public.app_login_attempts (
  key text        not null,
  ip  text        not null default '',
  at  timestamptz not null default now()
);
create index if not exists app_login_attempts_key_at on public.app_login_attempts (key, at);
alter table public.app_login_attempts enable row level security;
revoke all on public.app_login_attempts from public, anon, authenticated;

create or replace function public.app_client_ip()
returns text
language sql
stable
set search_path = public
as $$
  select coalesce(
    nullif(h ->> 'cf-connecting-ip', ''),
    nullif(btrim(split_part(coalesce(h ->> 'x-forwarded-for', ''), ',', 1)), ''),
    '')
  from (select coalesce(nullif(current_setting('request.headers', true), ''), '{}')::jsonb as h) q;
$$;
revoke all on function public.app_client_ip() from public, anon, authenticated;

create or replace function public.app_attempts_ok(p_key text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select count(*) filter (where ip = public.app_client_ip() and at > now() - interval '15 minutes') < 8
     and count(*) < 60
    from public.app_login_attempts
   where key = p_key and at > now() - interval '1 hour';
$$;
revoke all on function public.app_attempts_ok(text) from public, anon, authenticated;

create or replace function public.app_attempt_failed(p_key text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.app_login_attempts (key, ip) values (left(p_key, 60), left(public.app_client_ip(), 60));
  if random() < 0.05 then
    delete from public.app_login_attempts where at < now() - interval '1 day';
  end if;
end;
$$;
revoke all on function public.app_attempt_failed(text) from public, anon, authenticated;

-- Same body as 20261214_restore_login_binding.sql + the attempt limit.
-- «too_many_attempts» is raised; old app versions show their general error.
create or replace function public.app_login(p_phone text, p_password text)
returns table (id text, name text, phone text, role text, is_approved boolean, store_id text)
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  u     public.app_users%rowtype;
  ok    boolean := false;
  salt  text := coalesce(current_setting('app.password_salt', true), '');
  v_key text := left(coalesce(public.app_phone_key(p_phone), ''), 60);
begin
  if p_phone is null or p_password is null or length(p_password) = 0 then
    return;
  end if;
  if not public.app_attempts_ok(v_key) then
    raise exception 'too_many_attempts';
  end if;

  select * into u from public.app_users a where a.phone = p_phone limit 1;
  if not found or u.password is null or u.password = '' then
    perform public.app_attempt_failed(v_key);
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
    perform public.app_attempt_failed(v_key);
    perform pg_sleep(0.3);
    return;
  end if;

  delete from public.app_login_attempts a where a.key = v_key and a.ip = public.app_client_ip();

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

-- ── change my password ─────────────────────────────────────────────
-- Also signs the account out on every other phone or computer.
create or replace function public.app_change_password(p_old text, p_new text)
returns text
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_user text := public.app_user_id();
  v_key  text := 'pw:' || coalesce(v_user, '');
  v_hash text;
begin
  if auth.uid() is null or v_user is null then return 'not_logged_in'; end if;
  -- bcrypt reads only the first 72 bytes
  if length(coalesce(p_new, '')) < 8 or octet_length(p_new) > 72 then return 'invalid'; end if;
  if not public.app_attempts_ok(v_key) then return 'too_many_attempts'; end if;

  select password into v_hash from public.app_users where id::text = v_user;
  if coalesce(v_hash, '') = '' then return 'no_password'; end if;
  if v_hash not like '$2%' or extensions.crypt(coalesce(p_old, ''), v_hash) <> v_hash then
    perform public.app_attempt_failed(v_key);
    perform pg_sleep(0.3);
    return 'wrong_password';
  end if;

  update public.app_users
     set password = extensions.crypt(p_new, extensions.gen_salt('bf', 12))
   where id::text = v_user;
  delete from public.app_sessions where user_id = v_user and auth_uid <> auth.uid();
  delete from public.app_login_attempts where key = v_key;
  return 'ok';
end;
$$;
revoke all on function public.app_change_password(text, text) from public, anon;
grant execute on function public.app_change_password(text, text) to authenticated;

-- ── API quota: one caller can no longer use up everyone's daily share ─
-- The limits come from the caller, so they are capped here, and a caller who
-- is over the limit is not counted any more.
create or replace function public.app_rate_hit(p_fn text, p_per_user int, p_global int)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_caller text := coalesce(auth.uid()::text, 'anon');
  v_max    int  := least(p_per_user, case p_fn when 'place_details' then 15 when 'places' then 40 else 300 end);
  v_mine   int;
  v_all    int;
begin
  if p_fn is null or p_fn not in ('places', 'place_details', 'translate') then
    return false;
  end if;
  select coalesce(sum(hits), 0), coalesce(sum(hits) filter (where caller = v_caller), 0)
    into v_all, v_mine
    from public.api_usage where day = current_date and fn = p_fn;
  if v_all >= p_global or v_mine >= v_max then
    return false;
  end if;
  insert into public.api_usage (day, fn, caller, hits) values (current_date, p_fn, v_caller, 1)
  on conflict (day, fn, caller) do update set hits = public.api_usage.hits + 1;
  if random() < 0.01 then
    delete from public.api_usage where day < current_date - 14;
  end if;
  return true;
end;
$$;

-- 🔙 ROLLBACK
-- The dropped functions must not come back. To remove only the limits:
-- re-run 20261214_restore_login_binding.sql and 20261209_api_rate_limits.sql,
-- then: drop function public.app_change_password(text, text);
--       drop table public.app_login_attempts;
