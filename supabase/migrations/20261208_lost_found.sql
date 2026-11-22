-- ═══════════════════════════════════════════════════════════════════
-- 🔎 Kalar Guide — ونبوو و دۆزراوە (lost & found)
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once.
--
-- تەنها ئەدمین و «بەڕێوەبەری بەشی ونبوو» (کەسێک کە ئەدمین ژمارەکەی لە
-- app_settings.lost_found.editor_phone دادەنێت) دەتوانن بڵاو بکەنەوە.
-- هاوڵاتیان تەنها دەیبینن و پەیوەندی بە ژمارەکەوە دەکەن.
-- خشتەی کۆنی lost_found بەکارنایەت (مایگرەیشنی ٣١ دایخستووە).
-- ═══════════════════════════════════════════════════════════════════

create table if not exists public.lost_items (
  id            bigserial primary key,
  kind          text not null check (kind in ('lost', 'found')),
  category      text not null default 'other'
                check (category in ('documents', 'phone', 'keys', 'wallet', 'bag', 'jewelry', 'animal', 'other')),
  title         text not null check (length(btrim(title)) between 2 and 120),
  description   text check (description is null or length(description) <= 1000),
  place         text check (place is null or length(place) <= 120),
  image_url     text check (image_url is null or image_url like 'https://%'),
  contact_phone text check (contact_phone is null or length(contact_phone) <= 30),
  item_date     date,
  status        text not null default 'open' check (status in ('open', 'resolved')),
  created_by    text,
  created_at    timestamptz not null default now(),
  expires_at    timestamptz not null default now() + interval '30 days'
);

create index if not exists lost_items_list_idx on public.lost_items (kind, status, created_at desc);

-- ئەدمین، یان ئەو کەسەی ژمارەکەی وەک بەڕێوەبەری بەشەکە دانراوە
create or replace function public.app_can_manage_lost_found()
returns boolean
language sql stable security definer
set search_path = public
as $$
  select public.app_is_admin()
      or exists (
           select 1 from public.app_settings s
            where s.key = 'lost_found'
              and length(public.app_phone_key(s.value->>'editor_phone')) = 10
              and public.app_phone_key(s.value->>'editor_phone') = public.app_phone_key(public.app_phone()));
$$;
grant execute on function public.app_can_manage_lost_found() to anon, authenticated;

alter table public.lost_items enable row level security;

drop policy if exists read_live    on public.lost_items;
drop policy if exists editor_write on public.lost_items;
-- هاوڵاتیان: تەنها ئەوانەی ماوەیان بەسەر نەچووە. بەڕێوەبەر: هەموو
create policy read_live on public.lost_items for select
  using (expires_at > now() or public.app_can_manage_lost_found());
create policy editor_write on public.lost_items for all
  using (public.app_can_manage_lost_found())
  with check (public.app_can_manage_lost_found());

grant select, insert, update, delete on public.lost_items to anon, authenticated;
grant usage, select on sequence public.lost_items_id_seq to anon, authenticated;

-- Health check
select 'lost_items' as item, count(*) as rows from public.lost_items;
