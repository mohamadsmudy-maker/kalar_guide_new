-- ═══════════════════════════════════════════════════════════════════
-- 🧹 Kalar Guide — remove old tables the app never uses
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once. Already applied to production on 2026-11-22.
-- Checked first: no app code, Edge Function, foreign key or live trigger
-- uses them. (fuel_price_history, currency_price_history, favorite_stores
-- and lost_items are the ones in use and are NOT touched.)
-- ═══════════════════════════════════════════════════════════════════

drop view if exists public.current_fuel_prices;
drop view if exists public.public_profiles;

drop table if exists
  public.products, public.daily_offers, public.currency_rates, public.currency_history,
  public.official_departments, public.analytics_events, public.fuel_stations,
  public.fuel_prices_history, public.emergency_contacts, public.messages,
  public.conversations, public.gallery_likes, public.store_favorites,
  public.translations, public.weather, public.vendor_registration_requests,
  public.lost_found, public.banners, public.app_videos, public.profiles, public.fuel_types;

drop function if exists public.update_conversation_after_message();
drop function if exists public.handle_new_user();
do $$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = 'approve_vendor_request' loop
    execute 'drop function ' || f;
  end loop;
end $$;
