-- ═══════════════════════════════════════════════════════════════════
-- 🗂️ Kalar Guide — Storage limits + correct neighbourhood place counts
-- ═══════════════════════════════════════════════════════════════════
-- Storage: a size limit and only pictures / sound; nobody but an admin can
-- list the files (public links keep working); only admins add gallery photos;
-- uploading needs an app session. Removes the duplicate old policies.
-- Counts: three triggers changed neighborhoods.total_stores for one new place,
-- so the number drifted. Only the one that recounts stays.
-- Safe to run more than once.
-- ═══════════════════════════════════════════════════════════════════

do $$
declare p text;
begin
  if to_regclass('storage.objects') is null then
    raise notice 'storage not installed: skipped';
    return;
  end if;

  -- octet-stream: older app versions do not name the file type
  update storage.buckets set file_size_limit = 10 * 1024 * 1024,
         allowed_mime_types = array['image/*', 'application/octet-stream'] where id = 'images';
  update storage.buckets set file_size_limit = 10 * 1024 * 1024,
         allowed_mime_types = array['audio/*', 'image/*', 'application/octet-stream'] where id = 'complaints';
  update storage.buckets set file_size_limit = 20 * 1024 * 1024,
         allowed_mime_types = array['image/*', 'application/octet-stream'] where id = 'gallery_images';

  foreach p in array array[
    'Allow public uploads', 'Allow public selects', 'images_public_read',
    'Allow upload complaints files', 'Allow public upload',
    'Allow view complaints files', 'Allow public read', 'complaints_private_read',
    'Allow authenticated uploads to gallery', 'Allow authenticated users to upload',
    'Admin Uploads', 'Allow uploads to gallery images',
    'Public read access for gallery', 'Allow public read access', 'Public Read',
    'Public Access for gallery images',
    'store_gallery_public_read', 'store_gallery_auth_upload',
    'admin_read_files', 'gallery_admin_upload'] loop
    execute format('drop policy if exists %I on storage.objects', p);
  end loop;

  create policy admin_read_files on storage.objects for select
    using (bucket_id in ('images', 'complaints', 'gallery_images') and public.app_is_admin());
  create policy gallery_admin_upload on storage.objects for insert
    with check (bucket_id = 'gallery_images' and public.app_is_admin());
end $$;

drop trigger if exists trigger_update_dukan_count on public.dukan;
drop trigger if exists trigger_update_stores_count on public.dukan;
drop function if exists public.update_neighborhood_dukan_count();
drop function if exists public.update_neighborhood_stores_count();

do $$
begin
  if exists (select 1 from information_schema.columns where table_schema = 'public'
              and table_name = 'neighborhoods' and column_name = 'total_stores')
     and exists (select 1 from information_schema.columns where table_schema = 'public'
              and table_name = 'dukan' and column_name = 'neighborhood_id') then
    execute 'update public.neighborhoods n set total_stores = c.n
               from (select x.id, count(d.id) as n from public.neighborhoods x
                       left join public.dukan d on d.neighborhood_id = x.id group by x.id) c
              where c.id = n.id and n.total_stores is distinct from c.n';
  end if;
end $$;

-- old SECURITY DEFINER functions without a fixed search_path
do $$
declare f regprocedure;
begin
  for f in
    select p.oid::regprocedure from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.prosecdef
       and p.proname in ('increment_view', 'is_admin')
       and p.proconfig is null
  loop
    execute format('alter function %s set search_path = public', f);
  end loop;
end $$;

-- 🔙 ROLLBACK
-- update storage.buckets set file_size_limit = null, allowed_mime_types = null;
-- create policy images_public_read on storage.objects for select using (bucket_id = 'images');  -- only if listing is needed
