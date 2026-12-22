-- ═══════════════════════════════════════════════════════════════════
-- 📣 Kalar Guide — guest ids + complaint notifications
-- ═══════════════════════════════════════════════════════════════════
-- 1) user_id was a number in complaints, favorite_stores and reviews, but the
--    app also uses the Supabase id (a uuid):
--      • every complaint from a guest was refused (22P02)
--      • «my favourite places» failed for people who are logged in, because it
--        asks for both of their ids
--    The other tables already use text; now these three do as well.
-- 2) Nothing told the admin about a new complaint: the only trigger was an old
--    one with a placeholder key. It is replaced by app_push_webhook, like
--    breaking news. Needs the current send-complaint-notification function.
-- 3) client_ref: a complaint re-sent after a slow connection is saved once.
-- Safe to run more than once.
-- ═══════════════════════════════════════════════════════════════════

-- Policies that read the column have to be dropped while its type changes;
-- they are put back exactly as they were.
do $$
declare
  t     text;
  p     record;
  stmts text[];
  s     text;
begin
  foreach t in array array['complaints', 'favorite_stores', 'reviews'] loop
    if not exists (select 1 from information_schema.columns
                    where table_schema = 'public' and table_name = t
                      and column_name = 'user_id' and data_type <> 'text') then
      continue;
    end if;
    stmts := '{}';
    for p in select * from pg_policies where schemaname = 'public' and tablename = t loop
      stmts := stmts || (format('create policy %I on public.%I as %s for %s to %s',
                                p.policyname, t, p.permissive, p.cmd, array_to_string(p.roles, ', '))
                         || coalesce(' using (' || p.qual || ')', '')
                         || coalesce(' with check (' || p.with_check || ')', ''));
      execute format('drop policy %I on public.%I', p.policyname, t);
    end loop;
    execute format('alter table public.%I drop constraint if exists %I', t, t || '_user_id_fkey');
    execute format('alter table public.%I alter column user_id type text using user_id::text', t);
    foreach s in array stmts loop
      execute s;
    end loop;
  end loop;
end $$;
create index if not exists idx_complaints_user_id on public.complaints (user_id);

-- what the foreign keys did when an account is deleted
create or replace function public.app_user_rows_cleanup()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.complaints where user_id = old.id::text;
  delete from public.favorite_stores where user_id = old.id::text;
  update public.reviews set user_id = null where user_id = old.id::text;
  return old;
end;
$$;
revoke all on function public.app_user_rows_cleanup() from public, anon, authenticated;
drop trigger if exists app_user_rows_cleanup on public.app_users;
create trigger app_user_rows_cleanup
  after delete on public.app_users
  for each row execute function public.app_user_rows_cleanup();

alter table public.complaints
  add column if not exists client_ref text,
  add column if not exists notified_at timestamptz,
  add column if not exists status_notified text;
create unique index if not exists complaints_client_ref_key
  on public.complaints (client_ref) where client_ref is not null;

-- The sender and the first status are decided here, not by the phone.
-- One person can send 20 complaints a day.
create or replace function public.app_complaint_guard()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_caller text := coalesce(auth.uid()::text, 'ip:' || public.app_client_ip());
  v_hits   int;
begin
  -- the dashboard, the server and admins are not limited
  if coalesce(current_setting('role', true), '') not in ('anon', 'authenticated') or public.app_is_admin() then
    return new;
  end if;
  new.user_id     := coalesce(public.app_user_id(), auth.uid()::text);
  new.status      := 'pending';
  new.notified_at := null;

  insert into public.api_usage (day, fn, caller, hits) values (current_date, 'complaint', v_caller, 1)
  on conflict (day, fn, caller) do update set hits = public.api_usage.hits + 1
  returning hits into v_hits;
  if v_hits > 20 then
    raise exception 'too_many_complaints';
  end if;
  return new;
end;
$$;
revoke all on function public.app_complaint_guard() from public, anon, authenticated;
drop trigger if exists app_complaint_guard on public.complaints;
create trigger app_complaint_guard
  before insert on public.complaints
  for each row execute function public.app_complaint_guard();

-- ── notifications ──────────────────────────────────────────────────
drop trigger if exists complaint_status_trigger on public.complaints;
drop function if exists public.notify_complaint_status_change();

do $outer$
begin
  if to_regnamespace('net') is null then
    raise notice 'pg_net not installed: complaint webhook skipped';
    return;
  end if;

  create or replace function public.app_push_webhook()
  returns trigger
  language plpgsql
  security definer
  set search_path = public
  as $fn$
  declare
    r jsonb := to_jsonb(new);
    due boolean;
  begin
    due := case tg_table_name
      when 'news_tickers' then (r ->> 'is_active')::boolean and r ->> 'notified_at' is null
      when 'neighborhood_alerts' then r ->> 'notified_at' is null
      when 'complaints' then r ->> 'notified_at' is null
                             or r ->> 'status' is distinct from r ->> 'status_notified'
      else false end;
    if due then
      perform net.http_post(
        url := 'https://krqrhrqtmcpwpcsxkaql.supabase.co/functions/v1/' || tg_argv[0],
        body := jsonb_build_object('type', tg_op, 'table', tg_table_name, 'record', jsonb_build_object('id', new.id)),
        params := '{}'::jsonb,
        headers := '{"Content-Type": "application/json"}'::jsonb,
        timeout_milliseconds := 10000
      );
    end if;
    return new;
  end;
  $fn$;
  revoke all on function public.app_push_webhook() from public, anon, authenticated;

  -- first run: old complaints must not be announced as new ones
  if not exists (select 1 from pg_trigger where tgname = 'push_complaint' and tgrelid = 'public.complaints'::regclass) then
    update public.complaints set notified_at = now() where notified_at is null;
  end if;

  drop trigger if exists push_complaint on public.complaints;
  create trigger push_complaint
    after insert or update of status on public.complaints
    for each row execute function public.app_push_webhook('send-complaint-notification');
end
$outer$;

-- 🔙 ROLLBACK
-- drop trigger push_complaint on public.complaints;
-- drop trigger app_complaint_guard on public.complaints;
-- (user_id stays text: guests' ids are uuids)
