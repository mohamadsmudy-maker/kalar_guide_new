-- ═══════════════════════════════════════════════════════════════════
-- 🔑 Kalar Guide — vendor codes out of the public dukan table
-- ═══════════════════════════════════════════════════════════════════
-- dukan is readable by everyone, so anyone could read a place's secret vendor
-- code. The codes move to dukan_private (admins only). A trigger keeps every
-- app version working: a code written to dukan lands in dukan_private and the
-- public column stays empty. dukan.password (old login) is emptied too.
-- Safe to run more than once.
-- ═══════════════════════════════════════════════════════════════════

create table if not exists public.dukan_private (
  store_id    bigint primary key,
  vendor_code text,
  updated_at  timestamptz not null default now()
);
alter table public.dukan_private enable row level security;
revoke all on public.dukan_private from public, anon, authenticated;
grant select on public.dukan_private to authenticated;
drop policy if exists admin_read on public.dukan_private;
create policy admin_read on public.dukan_private for select to authenticated
  using ((select public.app_is_admin()));

alter table public.dukan add column if not exists password text;

create or replace function public.app_dukan_private()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text;
begin
  if tg_op = 'DELETE' then
    delete from public.dukan_private where store_id = old.id;
    return old;
  end if;
  v_code := nullif(btrim(new.vendor_code), '');
  if v_code is not null then
    insert into public.dukan_private (store_id, vendor_code) values (new.id, v_code)
    on conflict (store_id) do update set vendor_code = excluded.vendor_code, updated_at = now();
  end if;
  new.vendor_code := null;
  new.password := null;
  return new;
end;
$$;
revoke all on function public.app_dukan_private() from public, anon, authenticated;

-- «zz»: after trigger_generate_vendor_code (triggers run in name order)
drop trigger if exists zz_dukan_private on public.dukan;
create trigger zz_dukan_private
  before insert or update of vendor_code, password on public.dukan
  for each row execute function public.app_dukan_private();
drop trigger if exists zz_dukan_private_delete on public.dukan;
create trigger zz_dukan_private_delete
  after delete on public.dukan
  for each row execute function public.app_dukan_private();

-- move what is there now
update public.dukan set vendor_code = vendor_code
 where vendor_code is not null or password is not null;

create or replace function public.verify_vendor_code(p_store_id text, p_code text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_key text := 'vc:' || left(coalesce(p_store_id, ''), 40);
  ok boolean;
begin
  if not public.app_attempts_ok(v_key) then
    raise exception 'too_many_attempts';
  end if;
  select btrim(d.vendor_code) = btrim(coalesce(p_code, '')) into ok
    from public.dukan_private d where d.store_id::text = p_store_id;
  if not coalesce(ok, false) then
    perform public.app_attempt_failed(v_key);
    perform pg_sleep(0.3);
  end if;
  return coalesce(ok, false);
end;
$$;
grant execute on function public.verify_vendor_code(text, text) to anon, authenticated;

create or replace function public.app_request_vendor(
  p_phone text, p_password text, p_store_id text, p_vendor_code text)
returns text
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  s public.dukan%rowtype;
begin
  if length(coalesce(p_phone, '')) < 10 or length(coalesce(p_password, '')) < 8 then
    return 'invalid';
  end if;

  select * into s from public.dukan d where d.id::text = p_store_id limit 1;
  if not found or not public.verify_vendor_code(p_store_id, p_vendor_code) then
    return 'bad_code';
  end if;

  if exists (select 1 from public.app_users where phone = p_phone) then
    return 'phone_exists';
  end if;

  insert into public.app_users (name, phone, password, role, is_approved, store_id, created_at)
  values (s.name, p_phone,
          extensions.crypt(p_password, extensions.gen_salt('bf', 12)),
          'vendor_pending', false, s.id, now());
  return 'ok';
end;
$$;
grant execute on function public.app_request_vendor(text, text, text, text) to anon, authenticated;

-- 🔙 ROLLBACK
-- drop trigger zz_dukan_private on public.dukan;
-- update public.dukan d set vendor_code = p.vendor_code from public.dukan_private p where p.store_id = d.id;
-- then re-run the verify_vendor_code / app_request_vendor parts of 20261107_secure_login.sql
