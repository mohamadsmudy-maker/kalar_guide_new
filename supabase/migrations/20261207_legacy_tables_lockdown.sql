-- ═══════════════════════════════════════════════════════════════════
-- 🔒 Kalar Guide — lock down old tables the app no longer uses
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once.
--
-- Supabase Security Advisor: ئەم خشتانە RLS ـیان نییە، واتە هەر کەسێک کلیلی
-- anon ـی ئەپەکەی هەبێت (لە ناو APK ـدایە) دەتوانێت بیانخوێنێتەوە، بیانگۆڕێت
-- یان بیانسڕێتەوە. ئەپەکە هیچیان بەکارناهێنێت (کۆنن)، بۆیە RLS بێ هیچ policy
-- چالاک دەکرێت: تەنها service_role (و داشبۆردی Supabase) دەستی پێیان دەگات.
-- هیچ داتایەک ناسڕێتەوە.
-- ═══════════════════════════════════════════════════════════════════

do $$
declare
  t text;
begin
  foreach t in array array[
    'analytics_events', 'currency_history', 'fuel_types', 'daily_offers', 'app_videos',
    'fuel_stations', 'fuel_prices_history', 'currency_rates', 'official_departments',
    'profiles', 'lost_found'
  ] loop
    if to_regclass('public.' || t) is not null then
      execute format('alter table public.%I enable row level security', t);
      execute format('revoke insert, update, delete, truncate on public.%I from anon, authenticated', t);
    end if;
  end loop;

  -- ڤیوەکان بە دەسەڵاتی بانگکەر کار بکەن، نەک دروستکەر (SECURITY DEFINER VIEW)
  if to_regclass('public.current_fuel_prices') is not null then
    execute 'alter view public.current_fuel_prices set (security_invoker = true)';
  end if;
  if to_regclass('public.public_profiles') is not null then
    execute 'alter view public.public_profiles set (security_invoker = true)';
  end if;
end $$;

-- Health check: هەموو ئەمانە دەبێت rls = true بن
select c.relname as table_name, c.relrowsecurity as rls
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'r'
   and c.relname in ('analytics_events', 'currency_history', 'fuel_types', 'daily_offers', 'app_videos',
                     'fuel_stations', 'fuel_prices_history', 'currency_rates', 'official_departments',
                     'profiles', 'lost_found')
 order by 1;
