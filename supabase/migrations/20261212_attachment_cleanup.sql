-- ═══════════════════════════════════════════════════════════════════
-- 🧹 Kalar Guide — delete attachments with their row
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once.
--
-- کاتێک هەواڵ، سکاڵا، ڕووداو، ڤیدیۆ، شوێن، ونبوو، ڕیکلام... دەسڕێتەوە (یان
-- وێنەکەی دەگۆڕدرێت)، وێنە و دەنگە کۆنەکانی لە Storage دەسڕێنەوە.
-- • trigger ـێک لینکی فایلەکان لە ڕیزە کۆنەکە دەردەهێنێت
-- • تەنها ئەوانەی لە هیچ ڕیزێکی تردا بەکارنایەن (بۆ نموونە ڕیکلامێک کە
--   وێنەی هەواڵەکەی بەکاردەهێنێت) دەنێردرێن بۆ فەنکشنی delete-files
-- • delete-files دووبارە دەپشکنێت و تەنها فایلی بێخاوەن دەسڕێتەوە
-- هەروەها: سڕینەوەی فایل لە Storage تەنها بۆ ئەدمینە (پێشتر هەر کەسێک
-- دەیتوانی فایلی سکاڵاکان و گەلەری بسڕێتەوە).
-- ═══════════════════════════════════════════════════════════════════

-- لینکەکانی Storage لە ناو هەر JSON ـێک (هەموو ستوونەکانی ڕیزێک)
create or replace function public.app_storage_refs(p jsonb)
returns table (bucket text, path text)
language sql immutable
as $$
  select distinct m[1], m[2]
    from regexp_matches(coalesce(p::text, ''),
           '/storage/v1/object/public/([A-Za-z0-9_-]+)/([^"\\?#\s]+)', 'g') as m;
$$;

-- ئایا فایلەکە هێشتا لە شوێنێک بەکاردێت؟
create or replace function public.app_storage_in_use(p_bucket text, p_path text)
returns boolean
language plpgsql stable security definer
set search_path = public
as $$
declare
  needle text := '/storage/v1/object/public/' || p_bucket || '/' || p_path;
  t text;
  found_it boolean;
begin
  foreach t in array array['news', 'complaints', 'dukan', 'events', 'videos', 'gallery', 'lost_items',
                           'sponsored_slides', 'neighborhoods', 'departments', 'main_categories',
                           'complaint_instructions', 'emergency_services', 'store_services'] loop
    if to_regclass('public.' || t) is null then continue; end if;
    execute format('select exists (select 1 from public.%I x where strpos(to_jsonb(x)::text, $1) > 0)', t)
      into found_it using needle;
    if found_it then return true; end if;
  end loop;
  return false;
end;
$$;
revoke all on function public.app_storage_in_use(text, text) from public, anon, authenticated;

create or replace function public.app_cleanup_files()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  files jsonb;
begin
  select coalesce(jsonb_agg(jsonb_build_object('bucket', o.bucket, 'path', o.path)), '[]'::jsonb)
    into files
    from public.app_storage_refs(to_jsonb(old)) o
   where (tg_op = 'DELETE'
          or not exists (select 1 from public.app_storage_refs(to_jsonb(new)) n
                          where n.bucket = o.bucket and n.path = o.path))
     and not public.app_storage_in_use(o.bucket, o.path);

  if jsonb_array_length(files) > 0 and to_regnamespace('net') is not null then
    execute $q$select net.http_post(
      url := 'https://krqrhrqtmcpwpcsxkaql.supabase.co/functions/v1/delete-files',
      body := jsonb_build_object('files', $1),
      params := '{}'::jsonb,
      headers := '{"Content-Type": "application/json"}'::jsonb,
      timeout_milliseconds := 10000)$q$ using files;
  end if;
  return null;
end;
$$;
revoke all on function public.app_cleanup_files() from public, anon, authenticated;

do $$
declare t text;
begin
  foreach t in array array['news', 'complaints', 'dukan', 'events', 'videos', 'gallery', 'lost_items',
                           'sponsored_slides', 'neighborhoods', 'departments', 'complaint_instructions'] loop
    if to_regclass('public.' || t) is null then continue; end if;
    execute format('drop trigger if exists cleanup_files on public.%I', t);
    execute format('create trigger cleanup_files after delete or update on public.%I
                      for each row execute function public.app_cleanup_files()', t);
  end loop;
end $$;

-- 🔒 سڕینەوەی فایل لە Storage: تەنها ئەدمین (پێشتر هەر کەسێک)
do $$
begin
  if to_regclass('storage.objects') is null then return; end if;
  drop policy if exists "Allow delete complaints files" on storage.objects;
  drop policy if exists "Allow authenticated users to delete" on storage.objects;
  drop policy if exists "Admin Deletes" on storage.objects;
  drop policy if exists "Allow deletes from gallery images" on storage.objects;
  drop policy if exists admin_delete_files on storage.objects;
  create policy admin_delete_files on storage.objects for delete
    using (bucket_id in ('images', 'complaints', 'gallery_images') and public.app_is_admin());
end $$;
