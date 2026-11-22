-- ═══════════════════════════════════════════════════════════════════
-- 🧹 Kalar Guide — غیاباتی کرێکارانی خۆڵ و خاشاک (worker attendance)
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once.
--
-- سێ تیم: کرێکارانی سەر جادە، ناوبازاڕ، سەیارەی کابیسە. هەر تیمێک
-- چاودێرێکی هەیە (ئەدمین ژمارەی مۆبایلەکەی لە att_teams.supervisor_phone
-- دادەنێت). چاودێر تەنها کرێکارانی تیمی خۆی دەبینێت، ڕۆژانە ئەوانەی غیابن
-- نیشانە دەکات و دەینێرێت؛ هەموو کرێکارێکی تر «ئامادە» تۆمار دەکرێت.
--
--  • هەر کرێکارێک دەتوانێت لە یەک یان دوو شەفتدا بێت، هەر شەفتێک مووچەی
--    مانگانەی جیای هەیە (att_worker_shifts).
--  • شەفتی بەیانیان دوای ٥:٣٠ ی بەیانی (کاتی عێراق) نانێردرێت
--    (att_shifts.deadline). ئەدمین هەمیشە دەتوانێت ڕاستی بکاتەوە.
--  • زیادکردن و لابردنی کرێکار: چاودێر داواکاری دەنێرێت، ئەدمین پەسەندی دەکات.
--  • لێبڕین و ئیزافی کار: att_adjustments.
--  • ڕاپۆرتی مانگانە: app_att_month_report (تەنها ئەدمین؛ مووچە نهێنییە).
-- ═══════════════════════════════════════════════════════════════════

-- ── تیمەکان ──────────────────────────────────────────────────────
create table if not exists public.att_teams (
  key              text primary key check (key ~ '^[a-z_]{2,30}$'),
  name             text not null check (length(btrim(name)) between 2 and 60),
  supervisor_phone text check (supervisor_phone is null or length(supervisor_phone) <= 30),
  sort             int not null default 0
);
insert into public.att_teams (key, name, sort) values
  ('street',    'کرێکارانی سەر جادە', 1),
  ('market',    'ناوبازاڕ',           2),
  ('compactor', 'سەیارەی کابیسە',     3)
on conflict (key) do nothing;

-- ── شەفتەکان ─────────────────────────────────────────────────────
-- deadline: دوایین کاتی ناردن بە کاتی عێراق؛ null = تا کۆتایی ڕۆژ
create table if not exists public.att_shifts (
  key      text primary key check (key ~ '^[a-z_]{2,30}$'),
  name     text not null check (length(btrim(name)) between 2 and 60),
  deadline time,
  sort     int not null default 0
);
insert into public.att_shifts (key, name, deadline, sort) values
  ('morning', 'شەفتی بەیانیان', '05:30', 1),
  ('evening', 'شەفتی ئێواران',  null,    2)
on conflict (key) do nothing;

-- ── کرێکاران ─────────────────────────────────────────────────────
create table if not exists public.att_workers (
  id         bigserial primary key,
  team       text not null references public.att_teams(key) on update cascade,
  name       text not null check (length(btrim(name)) between 2 and 120),
  phone      text check (phone is null or length(phone) <= 30),
  note       text check (note is null or length(note) <= 300),
  active     boolean not null default true,
  created_at timestamptz not null default now(),
  removed_at timestamptz
);
create index if not exists att_workers_team_idx on public.att_workers (team, active, name);

-- شەفتەکانی هەر کرێکارێک و مووچەی مانگانەی هەر شەفتێک (دینار)
create table if not exists public.att_worker_shifts (
  worker_id      bigint not null references public.att_workers(id) on delete cascade,
  shift          text not null references public.att_shifts(key) on update cascade,
  monthly_salary numeric(12, 0) not null default 0 check (monthly_salary >= 0),
  primary key (worker_id, shift)
);

-- ── داواکاری زیادکردن / لابردن ───────────────────────────────────
create table if not exists public.att_requests (
  id                bigserial primary key,
  team              text not null references public.att_teams(key) on update cascade,
  kind              text not null check (kind in ('add', 'remove')),
  worker_id         bigint references public.att_workers(id) on delete cascade,
  name              text check (name is null or length(btrim(name)) between 2 and 120),
  phone             text check (phone is null or length(phone) <= 30),
  -- [{"shift": "morning", "salary": 350000}, ...]
  shifts            jsonb,
  reason            text check (reason is null or length(reason) <= 500),
  status            text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  requested_by      text,
  requested_by_name text,
  created_at        timestamptz not null default now(),
  reviewed_by       text,
  reviewed_at       timestamptz,
  review_note       text check (review_note is null or length(review_note) <= 500),
  check ((kind = 'add' and name is not null) or (kind = 'remove' and worker_id is not null))
);
create index if not exists att_requests_status_idx on public.att_requests (status, created_at desc);

-- ── ناردنی ڕۆژانە و تۆماری هەر کرێکارێک ──────────────────────────
create table if not exists public.att_submissions (
  team         text not null references public.att_teams(key) on update cascade,
  shift        text not null references public.att_shifts(key) on update cascade,
  work_date    date not null,
  submitted_by text,
  submitted_at timestamptz not null default now(),
  absent_count int not null default 0,
  total_count  int not null default 0,
  primary key (team, shift, work_date)
);

create table if not exists public.att_records (
  worker_id bigint not null references public.att_workers(id) on delete cascade,
  shift     text not null references public.att_shifts(key) on update cascade,
  work_date date not null,
  team      text not null references public.att_teams(key) on update cascade,
  present   boolean not null,
  primary key (worker_id, shift, work_date)
);
create index if not exists att_records_day_idx on public.att_records (team, shift, work_date);
create index if not exists att_records_month_idx on public.att_records (work_date);

-- ── لێبڕین و ئیزافی کار (بڕ بە دینار) ─────────────────────────────
create table if not exists public.att_adjustments (
  id         bigserial primary key,
  worker_id  bigint not null references public.att_workers(id) on delete cascade,
  shift      text references public.att_shifts(key) on update cascade,
  work_date  date not null default (now() at time zone 'Asia/Baghdad')::date,
  kind       text not null check (kind in ('deduction', 'overtime')),
  amount     numeric(12, 0) not null check (amount > 0),
  note       text check (note is null or length(note) <= 300),
  created_by text,
  created_at timestamptz not null default now()
);
create index if not exists att_adjustments_month_idx on public.att_adjustments (work_date, worker_id);

-- ═══════════════════════════════════════════════════════════════════
-- فەنکشنەکان
-- ═══════════════════════════════════════════════════════════════════

-- ئەمڕۆ و ئێستا بە کاتی عێراق
create or replace function public.app_att_now()
returns timestamp
language sql stable
as $$ select now() at time zone 'Asia/Baghdad'; $$;
grant execute on function public.app_att_now() to anon, authenticated;

-- ئەدمین، یان چاودێری ئەم تیمە (بە ژمارەی مۆبایل)
create or replace function public.app_att_can_team(p_team text)
returns boolean
language sql stable security definer
set search_path = public
as $$
  select public.app_is_admin()
      or exists (
           select 1 from public.att_teams t
            where t.key = p_team
              and length(public.app_phone_key(t.supervisor_phone)) = 10
              and public.app_phone_key(t.supervisor_phone) = public.app_phone_key(public.app_phone()));
$$;
grant execute on function public.app_att_can_team(text) to anon, authenticated;

-- ئەو تیمانەی بەکارهێنەر دەیانبینێت (ئەدمین: هەموو)
create or replace function public.app_att_my_teams()
returns table (key text, name text)
language sql stable security definer
set search_path = public
as $$
  select t.key, t.name from public.att_teams t
   where public.app_att_can_team(t.key)
   order by t.sort, t.key;
$$;
grant execute on function public.app_att_my_teams() to anon, authenticated;

-- لیستی کرێکارانی تیمێک بۆ شەفتێک، لەگەڵ تۆماری ئەمڕۆ (بێ مووچە)
create or replace function public.app_att_roster(p_team text, p_shift text, p_date date default null)
returns table (worker_id bigint, name text, phone text, present boolean)
language sql stable security definer
set search_path = public
as $$
  select w.id, w.name, w.phone, r.present
    from public.att_workers w
    join public.att_worker_shifts ws on ws.worker_id = w.id and ws.shift = p_shift
    left join public.att_records r
           on r.worker_id = w.id and r.shift = p_shift
          and r.work_date = coalesce(p_date, public.app_att_now()::date)
   where w.team = p_team
     and public.app_att_can_team(p_team)
     and (w.active or r.worker_id is not null)
   order by w.name;
$$;
grant execute on function public.app_att_roster(text, text, date) to anon, authenticated;

-- دۆخی ناردنی ئەمڕۆ بۆ تیم + شەفت (کاتی سێرڤەر، نەک مۆبایل)
create or replace function public.app_att_status(p_team text, p_shift text)
returns jsonb
language sql stable security definer
set search_path = public
as $$
  select jsonb_build_object(
           'date',         public.app_att_now()::date,
           'now',          to_char(public.app_att_now(), 'HH24:MI'),
           'deadline',     to_char(s.deadline, 'HH24:MI'),
           'open',         s.deadline is null or public.app_att_now()::time <= s.deadline,
           'submitted_at', sub.submitted_at,
           'absent_count', sub.absent_count,
           'total_count',  sub.total_count)
    from public.att_shifts s
    left join public.att_submissions sub
           on sub.team = p_team and sub.shift = s.key and sub.work_date = public.app_att_now()::date
   where s.key = p_shift and public.app_att_can_team(p_team);
$$;
grant execute on function public.app_att_status(text, text) to anon, authenticated;

-- ناردنی غیابات. هەموو کرێکارانی چالاکی ئەم تیمە و شەفتە تۆمار دەکرێن؛
-- ئەوانەی لە p_absent دان «غیاب»، ئەوانی تر «ئامادە».
-- چاودێر: تەنها ئەمڕۆ و پێش deadline (دەتوانێت دووبارە بینێرێتەوە تا ئەو کاتە).
-- ئەدمین: هەر ڕۆژێک، هەر کاتێک.
-- → 'ok' | 'forbidden' | 'closed' | 'invalid' | 'empty'
create or replace function public.app_att_submit(
  p_team text, p_shift text, p_absent bigint[], p_date date default null)
returns text
language plpgsql security definer
set search_path = public
as $$
declare
  v_admin    boolean := public.app_is_admin();
  v_now      timestamp := public.app_att_now();
  v_date     date := coalesce(p_date, public.app_att_now()::date);
  v_deadline time;
  v_total    int;
  v_absent   int;
begin
  if not public.app_att_can_team(p_team) then
    return 'forbidden';
  end if;
  select s.deadline into v_deadline from public.att_shifts s where s.key = p_shift;
  if not found then
    return 'invalid';
  end if;
  if not v_admin then
    if v_date <> v_now::date then
      return 'forbidden';
    end if;
    if v_deadline is not null and v_now::time > v_deadline then
      return 'closed';
    end if;
  end if;

  -- کرێکارانی ئەم لیستە: چالاکەکان، یان ئەوانەی پێشتر بۆ ئەو ڕۆژە تۆمار کراون
  create temporary table if not exists _att_roster (worker_id bigint primary key) on commit drop;
  truncate _att_roster;
  insert into _att_roster
  select w.id
    from public.att_workers w
    join public.att_worker_shifts ws on ws.worker_id = w.id and ws.shift = p_shift
   where w.team = p_team
     and (w.active or exists (select 1 from public.att_records r
                               where r.worker_id = w.id and r.shift = p_shift and r.work_date = v_date));

  select count(*) into v_total from _att_roster;
  if v_total = 0 then
    return 'empty';
  end if;

  insert into public.att_records (worker_id, shift, work_date, team, present)
  select ro.worker_id, p_shift, v_date, p_team,
         not (ro.worker_id = any (coalesce(p_absent, '{}'::bigint[])))
    from _att_roster ro
  on conflict (worker_id, shift, work_date)
    do update set present = excluded.present, team = excluded.team;

  select count(*) into v_absent
    from public.att_records r
   where r.team = p_team and r.shift = p_shift and r.work_date = v_date and not r.present;

  insert into public.att_submissions (team, shift, work_date, submitted_by, submitted_at, absent_count, total_count)
  values (p_team, p_shift, v_date, public.app_phone(), now(), v_absent, v_total)
  on conflict (team, shift, work_date)
    do update set submitted_by = excluded.submitted_by, submitted_at = excluded.submitted_at,
                  absent_count = excluded.absent_count, total_count = excluded.total_count;
  return 'ok';
end;
$$;
grant execute on function public.app_att_submit(text, text, bigint[], date) to anon, authenticated;

-- داواکاری زیادکردنی کرێکار
-- p_shifts: [{"shift": "morning", "salary": 350000}]
-- → 'ok' | 'forbidden' | 'invalid'
create or replace function public.app_att_request_add(
  p_team text, p_name text, p_phone text, p_shifts jsonb, p_reason text default null)
returns text
language plpgsql security definer
set search_path = public
as $$
begin
  if not public.app_att_can_team(p_team) then
    return 'forbidden';
  end if;
  if length(btrim(coalesce(p_name, ''))) < 2
     or jsonb_typeof(p_shifts) <> 'array' or jsonb_array_length(p_shifts) = 0
     or exists (select 1 from jsonb_array_elements(p_shifts) e
                 where not exists (select 1 from public.att_shifts s where s.key = e->>'shift')) then
    return 'invalid';
  end if;
  insert into public.att_requests (team, kind, name, phone, shifts, reason, requested_by, requested_by_name)
  values (p_team, 'add', btrim(p_name), nullif(btrim(coalesce(p_phone, '')), ''), p_shifts,
          nullif(btrim(coalesce(p_reason, '')), ''), public.app_phone(),
          (select u.name from public.app_current_user() u limit 1));
  return 'ok';
end;
$$;
grant execute on function public.app_att_request_add(text, text, text, jsonb, text) to anon, authenticated;

-- داواکاری لابردنی کرێکار → 'ok' | 'forbidden' | 'not_found' | 'duplicate'
create or replace function public.app_att_request_remove(p_worker_id bigint, p_reason text default null)
returns text
language plpgsql security definer
set search_path = public
as $$
declare
  v_team text;
begin
  select w.team into v_team from public.att_workers w where w.id = p_worker_id and w.active;
  if not found then
    return 'not_found';
  end if;
  if not public.app_att_can_team(v_team) then
    return 'forbidden';
  end if;
  if exists (select 1 from public.att_requests r
              where r.worker_id = p_worker_id and r.kind = 'remove' and r.status = 'pending') then
    return 'duplicate';
  end if;
  insert into public.att_requests (team, kind, worker_id, reason, requested_by, requested_by_name)
  values (v_team, 'remove', p_worker_id, nullif(btrim(coalesce(p_reason, '')), ''), public.app_phone(),
          (select u.name from public.app_current_user() u limit 1));
  return 'ok';
end;
$$;
grant execute on function public.app_att_request_remove(bigint, text) to anon, authenticated;

-- پەسەندکردن / ڕەتکردنەوەی داواکاری (تەنها ئەدمین).
-- p_shifts (ئارەزوومەندانە): ئەدمین دەتوانێت مووچە/شەفت پێش پەسەندکردن بگۆڕێت.
-- → 'ok' | 'forbidden' | 'not_found' | 'already' | 'invalid'
create or replace function public.app_att_review(
  p_id bigint, p_approve boolean, p_note text default null, p_shifts jsonb default null)
returns text
language plpgsql security definer
set search_path = public
as $$
declare
  r      public.att_requests%rowtype;
  v_wid  bigint;
  v_sh   jsonb;
begin
  if not public.app_is_admin() then
    return 'forbidden';
  end if;
  select * into r from public.att_requests where id = p_id for update;
  if not found then
    return 'not_found';
  end if;
  if r.status <> 'pending' then
    return 'already';
  end if;

  if p_approve then
    if r.kind = 'add' then
      v_sh := coalesce(p_shifts, r.shifts);
      if jsonb_typeof(v_sh) <> 'array' or jsonb_array_length(v_sh) = 0 then
        return 'invalid';
      end if;
      insert into public.att_workers (team, name, phone)
      values (r.team, r.name, r.phone) returning id into v_wid;
      insert into public.att_worker_shifts (worker_id, shift, monthly_salary)
      select v_wid, e->>'shift', greatest(coalesce((e->>'salary')::numeric, 0), 0)
        from jsonb_array_elements(v_sh) e
       where exists (select 1 from public.att_shifts s where s.key = e->>'shift')
      on conflict do nothing;
      update public.att_requests set worker_id = v_wid, shifts = v_sh where id = r.id;
    else
      update public.att_workers set active = false, removed_at = now() where id = r.worker_id;
    end if;
  end if;

  update public.att_requests
     set status = case when p_approve then 'approved' else 'rejected' end,
         reviewed_by = public.app_phone(), reviewed_at = now(),
         review_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = r.id;
  return 'ok';
end;
$$;
grant execute on function public.app_att_review(bigint, boolean, text, jsonb) to anon, authenticated;

-- ڕاپۆرتی مانگانە (تەنها ئەدمین). مووچەی ڕۆژانە = مووچەی مانگانە ÷ ٣٠.
--   absence_deduction = ڕۆژانی غیاب × مووچەی ڕۆژانە
--   net = مووچە − لێبڕینی غیاب − لێبڕینەکان + ئیزافی
-- لێبڕین/ئیزافییەک کە شەفتی دیاری نەکراوە دەخرێتە سەر یەکەم شەفتی کرێکارەکە.
create or replace function public.app_att_month_report(p_month date)
returns table (
  worker_id bigint, name text, team text, shift text, active boolean,
  monthly_salary numeric, days_present int, days_absent int,
  absence_deduction numeric, deductions numeric, overtime numeric, net numeric)
language sql stable security definer
set search_path = public
as $$
  with m as (
    select date_trunc('month', p_month)::date as d0,
           (date_trunc('month', p_month) + interval '1 month')::date as d1
  ),
  base as (
    select w.id, w.name, w.team, ws.shift, w.active, ws.monthly_salary,
           row_number() over (partition by w.id order by s.sort, ws.shift) as rn
      from public.att_workers w
      join public.att_worker_shifts ws on ws.worker_id = w.id
      join public.att_shifts s on s.key = ws.shift
  ),
  rec as (
    select r.worker_id, r.shift,
           count(*) filter (where r.present)::int     as p,
           count(*) filter (where not r.present)::int as a
      from public.att_records r, m
     where r.work_date >= m.d0 and r.work_date < m.d1
     group by 1, 2
  ),
  adj as (
    select b.id, b.shift,
           coalesce(sum(j.amount) filter (where j.kind = 'deduction'), 0) as ded,
           coalesce(sum(j.amount) filter (where j.kind = 'overtime'), 0)  as ot
      from base b
      join public.att_adjustments j
        on j.worker_id = b.id and (j.shift = b.shift or (j.shift is null and b.rn = 1)
                                   or (b.rn = 1 and not exists (select 1 from public.att_worker_shifts x
                                                                 where x.worker_id = b.id and x.shift = j.shift))),
           m
     where j.work_date >= m.d0 and j.work_date < m.d1
     group by 1, 2
  )
  select b.id, b.name, b.team, b.shift, b.active, b.monthly_salary,
         coalesce(rec.p, 0), coalesce(rec.a, 0),
         round(b.monthly_salary / 30.0 * coalesce(rec.a, 0)),
         coalesce(adj.ded, 0), coalesce(adj.ot, 0),
         b.monthly_salary - round(b.monthly_salary / 30.0 * coalesce(rec.a, 0))
           - coalesce(adj.ded, 0) + coalesce(adj.ot, 0)
    from base b
    left join rec on rec.worker_id = b.id and rec.shift = b.shift
    left join adj on adj.id = b.id and adj.shift = b.shift
   where public.app_is_admin()
     and (b.active or rec.worker_id is not null or adj.id is not null)
   order by b.team, b.name, b.rn;
$$;
grant execute on function public.app_att_month_report(date) to anon, authenticated;

-- ═══════════════════════════════════════════════════════════════════
-- RLS
-- ═══════════════════════════════════════════════════════════════════
alter table public.att_teams         enable row level security;
alter table public.att_shifts        enable row level security;
alter table public.att_workers       enable row level security;
alter table public.att_worker_shifts enable row level security;
alter table public.att_requests      enable row level security;
alter table public.att_submissions   enable row level security;
alter table public.att_records       enable row level security;
alter table public.att_adjustments   enable row level security;

drop policy if exists read_team   on public.att_teams;
drop policy if exists admin_write on public.att_teams;
create policy read_team   on public.att_teams for select using (public.app_att_can_team(key));
create policy admin_write on public.att_teams for all using (public.app_is_admin()) with check (public.app_is_admin());

drop policy if exists read_all    on public.att_shifts;
drop policy if exists admin_write on public.att_shifts;
create policy read_all    on public.att_shifts for select using (true);
create policy admin_write on public.att_shifts for all using (public.app_is_admin()) with check (public.app_is_admin());

-- چاودێر کرێکارانی تیمی خۆی دەبینێت؛ گۆڕین تەنها ئەدمین (چاودێر داواکاری دەنێرێت)
drop policy if exists read_team   on public.att_workers;
drop policy if exists admin_write on public.att_workers;
create policy read_team   on public.att_workers for select using (public.app_att_can_team(team));
create policy admin_write on public.att_workers for all using (public.app_is_admin()) with check (public.app_is_admin());

-- مووچە: تەنها ئەدمین (چاودێر لیستەکە لە app_att_roster وەردەگرێت)
drop policy if exists admin_all on public.att_worker_shifts;
create policy admin_all on public.att_worker_shifts for all using (public.app_is_admin()) with check (public.app_is_admin());

drop policy if exists read_team   on public.att_requests;
drop policy if exists admin_write on public.att_requests;
create policy read_team   on public.att_requests for select using (public.app_att_can_team(team));
create policy admin_write on public.att_requests for all using (public.app_is_admin()) with check (public.app_is_admin());

drop policy if exists read_team   on public.att_submissions;
drop policy if exists admin_write on public.att_submissions;
create policy read_team   on public.att_submissions for select using (public.app_att_can_team(team));
create policy admin_write on public.att_submissions for all using (public.app_is_admin()) with check (public.app_is_admin());

-- ناردن تەنها لە ڕێگەی app_att_submit (کە کاتەکە دەپشکنێت)
drop policy if exists read_team   on public.att_records;
drop policy if exists admin_write on public.att_records;
create policy read_team   on public.att_records for select using (public.app_att_can_team(team));
create policy admin_write on public.att_records for all using (public.app_is_admin()) with check (public.app_is_admin());

-- لێبڕین و ئیزافی: چاودێر بۆ کرێکارانی تیمی خۆی تۆماری دەکات، ئەدمین هەمووی
drop policy if exists read_team    on public.att_adjustments;
drop policy if exists team_insert  on public.att_adjustments;
drop policy if exists admin_change on public.att_adjustments;
drop policy if exists admin_delete on public.att_adjustments;
create policy read_team on public.att_adjustments for select
  using (exists (select 1 from public.att_workers w where w.id = worker_id and public.app_att_can_team(w.team)));
create policy team_insert on public.att_adjustments for insert
  with check (exists (select 1 from public.att_workers w where w.id = worker_id and public.app_att_can_team(w.team))
              and created_by is not distinct from public.app_phone());
create policy admin_change on public.att_adjustments for update
  using (public.app_is_admin()) with check (public.app_is_admin());
create policy admin_delete on public.att_adjustments for delete using (public.app_is_admin());

grant select, insert, update, delete on
  public.att_teams, public.att_shifts, public.att_workers, public.att_worker_shifts,
  public.att_requests, public.att_submissions, public.att_records, public.att_adjustments
  to anon, authenticated;
grant usage, select on sequence public.att_workers_id_seq, public.att_requests_id_seq,
  public.att_adjustments_id_seq to anon, authenticated;

-- Health check
select 'att_teams' as item, count(*) as rows from public.att_teams
union all select 'att_workers', count(*) from public.att_workers;
