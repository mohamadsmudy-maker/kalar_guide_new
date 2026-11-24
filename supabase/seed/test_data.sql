-- ═══════════════════════════════════════════════════════════════════
-- 🧪 Kalar Guide — test data (NOT a migration; run only for testing)
-- ═══════════════════════════════════════════════════════════════════
-- Fuel prices for 3 stations, currency prices for 3 exchange offices, each
-- with ~2 months of price history (for charts and PDFs), plus upcoming
-- events, on-duty pharmacy days, waste-truck days and lost & found items.
-- Everything is marked so test_data_cleanup.sql can remove it again:
--   history notes = 'داتای تاقیکاری', events color = '#1E88E4',
--   pharmacy/waste note = 'تاقیکاری', lost_items created_by = 'test-data'.
-- Breaking news and neighborhood alerts are NOT seeded (they send push
-- notifications to real phones).
-- ═══════════════════════════════════════════════════════════════════

-- ⛽ Fuel: بەنزینخانەی شار (48), بەنزینخانەی ڕاما (49), کەلار ئۆیڵ (51)
with s(id, normal, super, muhassen, gas) as (values
  (48::bigint, 1000, 1500, 1250, 9000),
  (49::bigint, 1050, 1450, 1250, 9500),
  (51::bigint, 1000, 1500, 1200, 9000))
update public.dukan d
   set fuel_prices = jsonb_build_object('normal', s.normal, 'super', s.super, 'muhassen', s.muhassen, 'gas', s.gas),
       prices_active = true
  from s where d.id = s.id;

-- 8 changes per type over the last ~60 days, ending at the current price
with s(id, t, base) as (values
  (48::bigint, 'normal', 1000), (48, 'super', 1500), (48, 'muhassen', 1250), (48, 'gas', 9000),
  (49::bigint, 'normal', 1050), (49, 'super', 1450), (49, 'muhassen', 1250), (49, 'gas', 9500),
  (51::bigint, 'normal', 1000), (51, 'super', 1500), (51, 'muhassen', 1200), (51, 'gas', 9000)),
steps(k, delta) as (values (0, -150), (1, -100), (2, -125), (3, -50), (4, -75), (5, 25), (6, -25), (7, 0)),
p as (
  select s.id, s.t, k, s.base + delta * (case when s.t = 'gas' then 10 else 1 end) as price,
         now() - make_interval(days => 60 - k * 8, hours => (s.id % 5)::int) as at
    from s cross join steps)
insert into public.fuel_price_history (station_id, fuel_type, old_price, new_price, updated_by_name, notes, created_at)
select id, t, lag(price) over (partition by id, t order by k), price, 'خاوەنی شوێن', 'داتای تاقیکاری', at
  from p;

-- 💵 Currency: نوسینگەی سامان (98), نوسینگەی ماکۆ (99), نوسینگەی البیاتی (100)
with s(id, buy, sell, g_buy, g_sell) as (values
  (98::bigint, 153500, 154000, 520000, 525000),
  (99::bigint, 153250, 153750, 521000, 526000),
  (100::bigint, 153750, 154250, 519000, 524000))
update public.dukan d
   set currency_prices = jsonb_build_object(
         'usd', jsonb_build_object('buy', s.buy, 'sell', s.sell, 'updated_at', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')),
         'gold_21', jsonb_build_object('buy', s.g_buy, 'sell', s.g_sell, 'updated_at', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'))),
       prices_active = true
  from s where d.id = s.id;

with s(id, t, buy, sell) as (values
  (98::bigint, 'usd', 153500, 154000), (99, 'usd', 153250, 153750), (100, 'usd', 153750, 154250),
  (98::bigint, 'gold_21', 520000, 525000), (99, 'gold_21', 521000, 526000), (100, 'gold_21', 519000, 524000)),
steps(k, delta) as (values (0, -1500), (1, -750), (2, -1250), (3, 250), (4, -500), (5, 750), (6, 250), (7, -250), (8, 500), (9, 0)),
p as (
  select s.id, s.t, k,
         s.buy + delta * (case when s.t = 'gold_21' then 4 else 1 end) as buy,
         s.sell + delta * (case when s.t = 'gold_21' then 4 else 1 end) as sell,
         now() - make_interval(days => 60 - k * 6, hours => (s.id % 7)::int) as at
    from s cross join steps)
insert into public.currency_price_history
  (station_id, currency_type, old_buy_price, new_buy_price, old_sell_price, new_sell_price, updated_by_name, notes, created_at)
select id, t,
       lag(buy) over (partition by id, t order by k), buy,
       lag(sell) over (partition by id, t order by k), sell,
       'خاوەنی شوێن', 'داتای تاقیکاری', at
  from p;

-- 📅 Events (upcoming)
insert into public.events (title_ku, description_ku, start_date, end_date, location_name, address, category, color, organizer, contact_phone, is_published, is_featured)
values
  ('پاککردنەوەی گشتیی شار', 'هەڵمەتی پاککردنەوەی شەقام و پارکەکانی کەلار بە بەشداریی هاوڵاتیان.',
   date_trunc('day', now()) + interval '3 days 9 hours', date_trunc('day', now()) + interval '3 days 13 hours',
   'پارکی کەلار', 'کەلار', 'گشتی', '#1E88E4', 'سەرۆکایەتی شارەوانی کەلار', '07701234567', true, true),
  ('سیمیناری کەرەسەی بیناسازی', 'سیمینارێک دەربارەی کەرەسە نوێیەکانی بیناسازی بۆ ئەندازیاران.',
   date_trunc('day', now()) + interval '6 days 17 hours', date_trunc('day', now()) + interval '6 days 19 hours',
   'هۆڵی شارەوانی', 'کەلار', 'گشتی', '#1E88E4', 'سەرۆکایەتی شارەوانی کەلار', '07701234567', true, false),
  ('پێشانگای کتێب', 'پێشانگای کتێب بۆ ماوەی سێ ڕۆژ.',
   date_trunc('day', now()) + interval '10 days 10 hours', date_trunc('day', now()) + interval '12 days 20 hours',
   'سەنتەری ڕۆشنبیری کەلار', 'کەلار', 'گشتی', '#1E88E4', 'ئیدارەی گەرمیان', '07701234566', true, false);

-- 💊 On-duty pharmacy: دەرمانخانەی دایک (199)
insert into public.pharmacy_duty (duty_date, dukan_id, name, phone, address, latitude, longitude, note)
select current_date + g, d.id, d.name, d.phone, coalesce(d.address, 'کەلار'), d.latitude, d.longitude, 'تاقیکاری'
  from public.dukan d, generate_series(0, 6, 3) g
 where d.id = 199;

-- 🚛 Waste truck days for a few neighborhoods (existing schedules are kept)
insert into public.waste_schedule (neighborhood_id, neighborhood_name, weekdays, time_text, note, updated_at)
select n.id, n.name_ku, w.days, w.t, 'تاقیکاری', now()
  from public.neighborhoods n
  join (values (1, '{1,3,5}'::int2[], 'بەیانی ٧–٩'), (2, '{2,4,6}'::int2[], 'بەیانی ٧–٩'),
               (3, '{1,4}'::int2[], 'ئێوارە ٤–٦'), (4, '{2,5}'::int2[], 'بەیانی ٨–١٠'),
               (5, '{3,6}'::int2[], 'ئێوارە ٥–٧')) w(id, days, t) on w.id = n.id
on conflict (neighborhood_id) do nothing;

-- 🔎 Lost & found
insert into public.lost_items (kind, category, title, description, place, contact_phone, item_date, created_by)
values
  ('lost', 'wallet', 'جزدانی ڕەش', 'جزدانێکی چەرمی ڕەش، کارتی تێدایە.', 'بازاڕی کەلار', '07701234567', current_date - 1, 'test-data'),
  ('found', 'keys', 'کلیلی ئۆتۆمبێل', 'کلیلی ئۆتۆمبێلی تۆیۆتا لە نزیک پارک دۆزرایەوە.', 'پارکی کەلار', '07701234567', current_date - 2, 'test-data'),
  ('lost', 'phone', 'مۆبایلی سامسۆنگ', 'ڕەنگی شین، کەڤەری ڕەشی هەیە.', 'گەڕەکی ئازادی', '07701234567', current_date - 3, 'test-data');
