-- 🗂️ ئەلبومی گەلەری (فۆڵدەر بۆ چەند وێنەیەک: سروشت، فێستیڤاڵ...) + داخستنی gallery
--
-- 1) gallery_albums: هەموو کەس دەیبینێت، تەنها ئەدمین دەینووسێت.
-- 2) gallery.album_id: هەر وێنەیەک دەتوانێت لە ئەلبومێکدا بێت (سڕینەوەی ئەلبوم
--    وێنەکان ناسڕێتەوە، تەنها لە ئەلبومەکە دەریان دەکات).
-- 3) gallery پێشتر سیاسەتی «Allow all» ـی هەبوو: هەر کەسێک (تەنانەت بێ چوونەژوورەوە)
--    دەیتوانی وێنە زیاد/دەستکاری/سڕینەوە بکات. ئێستا وەک videos: read_all + admin_write.
--    ژمارەی بینین بە increment_gallery_view (security definer) دەبێت، کار دەکات.

create table if not exists public.gallery_albums (
  id          bigint generated always as identity primary key,
  title       text not null check (char_length(btrim(title)) between 1 and 120),
  description text check (description is null or char_length(description) <= 1000),
  category    text not null default 'general',
  cover_url   text,
  created_at  timestamptz not null default now()
);

alter table public.gallery_albums enable row level security;
drop policy if exists read_all on public.gallery_albums;
drop policy if exists admin_write on public.gallery_albums;
create policy read_all on public.gallery_albums for select using (true);
create policy admin_write on public.gallery_albums for all
  using (public.app_is_admin()) with check (public.app_is_admin());

revoke all on public.gallery_albums from anon, authenticated;
grant select on public.gallery_albums to anon, authenticated;
grant insert, update, delete on public.gallery_albums to authenticated;

alter table public.gallery
  add column if not exists album_id bigint references public.gallery_albums(id) on delete set null,
  add column if not exists image_path text;
create index if not exists gallery_album_id_idx on public.gallery(album_id);

-- 🔒 gallery: سیاسەتە کۆنە کراوەکان لادەبرێن
drop policy if exists "Public can view gallery" on public.gallery;
drop policy if exists "Admin can insert gallery" on public.gallery;
drop policy if exists "Admin can delete gallery" on public.gallery;
drop policy if exists "Allow all for gallery" on public.gallery;
drop policy if exists "Enable read access for all users" on public.gallery;
drop policy if exists "Enable insert for authenticated users only" on public.gallery;
drop policy if exists "Enable update and delete for authenticated users only" on public.gallery;
drop policy if exists "Enable delete for authenticated users only" on public.gallery;
drop policy if exists read_all on public.gallery;
drop policy if exists admin_write on public.gallery;
create policy read_all on public.gallery for select using (true);
create policy admin_write on public.gallery for all
  using (public.app_is_admin()) with check (public.app_is_admin());

revoke insert, update, delete, truncate, trigger, references on public.gallery from anon;
grant select on public.gallery to anon, authenticated;
grant insert, update, delete on public.gallery to authenticated;
