-- RLS behaviour tests. Run after 00_mock_supabase.sql and the migrations.
-- Any failed check raises an exception, so psql -v ON_ERROR_STOP=1 exits non-zero.
\set ON_ERROR_STOP 1

create schema t;
grant usage on schema t to anon, authenticated;

-- number of rows the statement touched; -1 if RLS rejected it
create function t.rows(stmt text) returns int language plpgsql as $$
declare n int;
begin
  execute stmt;
  get diagnostics n = row_count;
  return n;
exception
  when insufficient_privilege then return -1;
  when check_violation then return -2;
end $$;

create function t.check(ok boolean, what text) returns void language plpgsql as $$
begin
  if not coalesce(ok, false) then raise exception 'FAILED: %', what; end if;
  raise notice 'ok: %', what;
end $$;

create function t.as_user(uid text) returns void language sql as $$
  select set_config('test.uid', uid, false), set_config('test.jwt', '', false);
$$;

-- a Google session: uid + JWT claims as Supabase issues them
create function t.as_google(uid text, email text, anon boolean default false) returns void language sql as $$
  select set_config('test.uid', uid, false),
         set_config('test.jwt', json_build_object(
           'email', email, 'is_anonymous', anon,
           'app_metadata', json_build_object('provider', 'google', 'providers', json_build_array('google')),
           'user_metadata', json_build_object('full_name', 'Ali Kalar'))::text, false);
$$;

grant execute on all functions in schema t to anon, authenticated;

-- seed
insert into dukan(id, name, vendor_code) values (1, 'A', '111'), (2, 'B', '222');
-- station 3 belongs to the vendor only through its phone number
insert into dukan(id, name, phone, currency_prices) values (3, 'C', '07500000002', '{"USD": {"buy": 150000, "sell": 151000}}');
insert into dukan(id, name, phone) values (4, 'D', '+964 750 000 0002'), (5, 'E', '0750 000 0009');
insert into app_users(name, phone, password, role, is_approved, store_id) values
  ('admin', '07500000001', 'adminpass', 'admin', true, null),
  ('vend',  '07500000002', 'vendpass1', 'vendor', true, 1),
  ('dept',  '07500000003', 'deptpass1', 'department', true, null),
  ('cust',  '07500000004', 'custpass1', 'customer', true, null);
insert into departments(id, name_ku, user_phone) values (1, 'D1', '07500000003'), (2, 'D2', 'other');
insert into news(title, store_id) values ('n1', 1), ('n2', 2);
insert into events(id, title) values (1, 'e1');
insert into complaints(user_id) values ('someone-else');

set role authenticated;

-- ── guest ────────────────────────────────────────────────────────
select t.as_user('00000000-0000-0000-0000-00000000000a');
select t.check(app_role() = 'guest', 'guest has no role');
select t.check(t.rows($$update dukan set name = 'x'$$) = 0, 'guest cannot edit stores');
select t.check(t.rows($$update app_users set role = 'admin'$$) = 0, 'guest cannot promote users');
select t.check((select count(*) from app_users) = 0, 'guest cannot read users');
select t.check((select count(*) from complaints) = 0, 'guest cannot read others complaints');
select t.check(t.rows($$insert into complaints(user_id) values ('00000000-0000-0000-0000-00000000000a')$$) = 1,
               'guest can submit a complaint');
select t.check((select count(*) from complaints) = 1, 'guest sees own complaint');
select increment_views(id) from news where title = 'n1';
select t.check((select views from news where title = 'n1') = 1, 'view counter works through RPC');
select t.check((select increment_news_shares(id::text) from news where title = 'n1') = 1, 'guest share counter works through RPC');
select t.check((select increment_news_shares(id::text) from news where title = 'n1') = 2, 'share counter returns the new total');
select t.check(t.rows($$update news set shares = 100$$) = 0, 'guest cannot set shares directly');
select increment_event_views('1');
select t.check((select views from events where id = 1) = 1, 'event view counter works');
select t.check(not exists (select 1 from app_current_user()), 'no session -> no profile');
select t.check(app_update_fuel_price(1, 'normal', 1500) = 'not_logged_in', 'guest cannot save fuel price');

select app_presence_ping('device-aaaa1111', null, null, 'customer', '1.1.0', 'android', 'ku', null);
select app_presence_ping('device-aaaa1111', null, null, 'customer', '1.1.0', 'android', 'ar', null);
select app_presence_ping('short', null, null, 'customer', '1.1.0', 'android', 'ku', null);
select t.check((select count(*) from active_users) = 0, 'guest cannot read the live users table');
-- ── customer ─────────────────────────────────────────────────────
select t.check(not exists (select 1 from app_login('07500000004', 'wrong')), 'wrong password rejected');
select t.check((select role from app_login('07500000004', 'custpass1')) = 'customer', 'customer login');
select t.check(app_role() = 'customer', 'session bound as customer');

select t.check(t.rows($$insert into price_types(kind, key, name_ku, grp) values ('fuel', 'x', 'x', 'fuel')$$) = -1, 'customer cannot add price types');
select t.check(t.rows($$insert into pharmacy_duty(duty_date, name) values (current_date, 'x')$$) = -1, 'customer cannot add on-duty pharmacies');
select t.check(t.rows($$insert into neighborhood_alerts(neighborhood_id, title) values (1, 'x')$$) = -1, 'customer cannot send neighborhood alerts');
select t.check(t.rows($$insert into waste_schedule(neighborhood_id, weekdays) values (1, '{1}')$$) = -1, 'customer cannot set collection days');
select t.check(t.rows($$insert into sponsored_slides(title, image_url) values ('x', 'u')$$) = -1, 'customer cannot add sponsored slides');
select t.check(t.rows($$delete from price_types$$) = 0, 'customer cannot delete price types');
select t.check((select count(*) from price_types) >= 17, 'everyone can read price types');
do $$ begin
  perform app_admin_stats(7);
  raise exception 'FAILED: customer read admin stats';
exception when insufficient_privilege then raise notice 'ok: customer cannot read admin stats';
end $$;
select app_log_search('كەلار  ', 0, 'ku');
select app_log_search('07501234567', 0, 'ku');
select app_log_search('a', 0, 'ku');
select t.check((select count(*) from search_logs) = 0, 'customer cannot read search logs');
do $$ begin
  perform get_presence_stats();
  raise exception 'FAILED: customer read presence stats';
exception when insufficient_privilege then raise notice 'ok: customer cannot read presence stats';
end $$;
-- ── vendor (store 1) ─────────────────────────────────────────────
select t.as_user('00000000-0000-0000-0000-00000000000b');
select app_login('07500000002', 'vendpass1');
select t.check(app_role() = 'vendor' and app_store_id() = '1', 'vendor bound to store 1');
select t.check(t.rows($$update dukan set fuel_prices = '{}' where id = 1$$) = 1, 'vendor edits own store');
select t.check(t.rows($$update dukan set fuel_prices = '{}' where id = 2$$) = 0, 'vendor cannot edit other store');
select t.check(t.rows($$insert into news(title, store_id) values ('v', 1)$$) = 1, 'vendor posts news for own store');
select t.check(t.rows($$insert into news(title, store_id) values ('v', 2)$$) = -1, 'vendor cannot post for other store');
select t.check(t.rows($$insert into fuel_price_history(station_id, price) values (1, 1)$$) = 1, 'vendor adds own price history');
select t.check(t.rows($$insert into fuel_price_history(station_id, price) values (2, 1)$$) = -1, 'vendor cannot add other price history');
select t.check(t.rows($$delete from dukan where id = 1$$) = 0, 'vendor cannot delete stores');
select t.check(app_update_fuel_price(1, 'normal', 1500, 'n') = 'ok', 'vendor saves fuel price via RPC');
select t.check(t.rows($$update dukan set prices_active = false where id = 1$$) = 1, 'vendor update of own station runs');
select t.check((select prices_active from dukan where id = 1), 'vendor cannot deactivate station prices');
select t.check(t.rows($$update dukan set featured_until = now() + interval '30 days' where id = 1$$) = 1, 'vendor update with featured_until runs');
select t.check((select featured_until is null from dukan where id = 1), 'vendor cannot feature own store');
select t.check(t.rows($$insert into app_settings(key, value) values ('general_fuel_prices', '{"normal": 1}')$$) = -1, 'vendor cannot set general prices');
select t.check((select (fuel_prices->>'normal')::numeric from dukan where id = 1) = 1500, 'fuel price stored');
select t.check(app_update_fuel_price(2, 'normal', 1500) = 'forbidden', 'vendor cannot price other station');
select t.check(app_update_fuel_price(1, 'normal', 0) = 'invalid', 'zero fuel price rejected');
select t.check(app_update_fuel_price(99, 'normal', 1500) = 'not_found', 'unknown station');
select t.check(app_update_currency_price(3, 'USD', 157000, 158000) = 'ok', 'vendor saves currency for station linked by phone');
select t.check(app_update_currency_price(4, 'USD', 157000, 158000) = 'ok', 'phone match ignores +964 / spaces');
select t.check(app_update_currency_price(5, 'USD', 157000, 158000) = 'forbidden', 'other vendor phone is forbidden');
select t.check((select (currency_prices->'USD'->>'sell')::numeric from dukan where id = 3) = 158000, 'currency price stored');
select t.check((select old_buy_price = 150000 and new_sell_price = 158000 and updated_by_name = 'vend'
                  from currency_price_history where station_id = 3), 'currency history row written');
select t.check(app_update_currency_price(3, 'USD', 0, 0) = 'invalid', 'empty currency price rejected');
select app_set_fcm_token('tok');

-- ── department (department 1) ────────────────────────────────────
select t.as_user('00000000-0000-0000-0000-00000000000c');
select app_login('07500000003', 'deptpass1');
select t.check(t.rows($$update departments set name_ku = 'x' where id = 1$$) = 1, 'department edits own');
select t.check(t.rows($$update departments set name_ku = 'x' where id = 2$$) = 0, 'department cannot edit other');
select t.check(t.rows($$insert into department_services(department_id, name) values (1, 's')$$) = 1, 'department adds own service');
select t.check(t.rows($$insert into department_services(department_id, name) values (2, 's')$$) = -1, 'department cannot add to other');

-- ── admin ────────────────────────────────────────────────────────
select t.as_user('00000000-0000-0000-0000-00000000000d');
select app_login('07500000001', 'adminpass');
select t.check((select count(*) from app_users) = 4, 'admin reads users');
select t.check((select count(*) from complaints) = 2, 'admin reads all complaints');
select t.check(t.rows($$update complaints set status = 'done'$$) = 2, 'admin updates complaints');
select t.check(app_update_currency_price(2, 'EUR', 1, 2) = 'ok', 'admin saves any station price');
select t.check(t.rows($$insert into pharmacy_duty(duty_date, name, dukan_id) values (current_date, 'دەرمانخانەی شیفا', 1)$$) = 1, 'admin adds an on-duty pharmacy');
select t.check((select count(*) from pharmacy_duty) = 1, 'everyone can read on-duty pharmacies');
select t.check(t.rows($$insert into neighborhood_alerts(neighborhood_id, title) values (2, 'بڕینی ئاو')$$) = 1, 'admin adds a neighborhood alert');
select t.check((select notified_at is null from neighborhood_alerts where neighborhood_id = 2), 'new neighborhood alert is waiting for its push');
select t.check(t.rows($$insert into waste_schedule(neighborhood_id, neighborhood_name, weekdays, time_text) values (2, 'شۆڕش', '{6,1,3}', '07:00')$$) = 1, 'admin sets collection days');
select t.check(t.rows($$insert into waste_schedule(neighborhood_id, weekdays) values (3, '{9}')$$) = -2, 'invalid weekday rejected');
select t.check((select count(*) from waste_schedule) = 1, 'everyone can read collection days');
select t.check(t.rows($$insert into sponsored_slides(title, image_url) values ('Live ad', 'https://x/1.jpg')$$) = 1, 'admin adds a sponsored slide');
select t.check(t.rows($$insert into sponsored_slides(title, image_url, starts_on, ends_on) values ('Old ad', 'u', current_date - 60, current_date - 30)$$) = 1, 'admin adds an expired slide');
select t.check(t.rows($$insert into sponsored_slides(title, image_url, is_active) values ('Paused ad', 'u', false)$$) = 1, 'admin adds a paused slide');
select t.check((select count(*) from sponsored_slides) = 3, 'admin sees all slides');
select t.check(t.rows($$insert into sponsored_slides(title, image_url, action_type, action_value, is_active) values ('News ad', 'u', 'news', '5', false)$$) = 1, 'slide can open a news item');
select t.check(t.rows($$insert into sponsored_slides(title, image_url, action_type) values ('x', 'u', 'sms')$$) = -2, 'unknown action rejected');
select t.check(t.rows($$update dukan set prices_active = false where id = 2$$) = 1, 'admin deactivates station prices');
select t.check(not (select prices_active from dukan where id = 2), 'station prices are inactive');
select t.check(t.rows($$update dukan set featured_until = now() + interval '30 days' where id = 2$$) = 1, 'admin features a store');
select t.check((select featured_until > now() from dukan where id = 2), 'store is featured');
select t.check(t.rows($$update dukan set featured_until = null where id = 2$$) = 1, 'admin unfeatures a store');
select t.check(t.rows($$insert into app_settings(key, value) values ('general_fuel_prices', '{"normal": 1000}')$$) = 1, 'admin sets general prices');
select t.check(t.rows($$update app_users set is_approved = false where phone = '07500000002'$$) = 1, 'admin revokes vendor');
select t.check((app_admin_stats(7)->>'days')::int = 7, 'admin stats days');
select t.check((app_admin_stats(7)->'totals'->>'complaints')::int = 2, 'admin stats totals');
select t.check(jsonb_array_length(app_admin_stats(7)->'complaints'->'daily') = 7, 'admin stats daily series covers the period');
select t.check((app_admin_stats(7)->'complaints'->>'now')::int = 2, 'admin stats counts new complaints');
select t.check((app_admin_stats(9999)->>'days')::int = 365, 'admin stats caps the period');
select t.check((select count(*) from search_logs) = 1, 'search log keeps one clean row (phone numbers and 1-letter text dropped)');
select t.check((app_admin_stats(7)->'search'->>'now')::int = 1, 'admin stats counts searches');
select t.check((get_presence_stats()->>'online_now')::int = 1, 'presence: one install, pinged twice, short id ignored');
select t.check((select language from active_users where device_id = 'device-aaaa1111') = 'ar', 'presence ping updates the row');
select t.check((app_admin_stats(7)->'users'->>'online')::int = 1, 'admin stats show online users');
select t.check((app_admin_stats(7)->'search'->'no_results'->0->>'name') = 'كەلار', 'no-result searches are listed');
select t.check((select count(*) from price_types where kind = 'fuel') = 7, 'fuel types seeded');
select t.check((select count(*) from price_types where kind = 'currency') = 10, 'currency types seeded');
select t.check(t.rows($$insert into price_types(kind, key, name_ku, grp) values ('fuel', 'diesel', 'دیزڵ', 'fuel')$$) = 1, 'admin adds a fuel type');
select t.check(t.rows($$update price_types set sort_order = 99 where key = 'diesel'$$) = 1, 'admin reorders');
select t.check(t.rows($$delete from price_types where key = 'diesel'$$) = 1, 'admin deletes a type');

reset role;
select t.check((select role from app_sessions where auth_uid = '00000000-0000-0000-0000-00000000000b') = 'customer',
               'revoked vendor session drops to customer');
set role authenticated;
select t.as_user('00000000-0000-0000-0000-00000000000b');
select t.check((select role from app_current_user()) = 'customer',
               'app shows the revoked vendor as customer');
select t.check((select is_approved from app_current_user()) = false, 'approval status still reported');
reset role;
select t.check((select fcm_token from app_users where phone = '07500000002') = 'tok', 'fcm token saved via RPC');
select t.check((select bool_and(password like '$2%') from app_users), 'legacy passwords upgraded to bcrypt');

-- ── per-user rows ────────────────────────────────────────────────
insert into favorite_stores(user_id, store_id) values ('999', 1);
insert into reviews(store_id, user_id, rating, is_approved) values (1, '999', 5, true), (1, '999', 1, false);
set role authenticated;
select t.as_user('00000000-0000-0000-0000-0000000000ee');   -- not logged in
select t.check((select count(*) from favorite_stores) = 0, 'cannot see others favorites');
select t.check(t.rows($$insert into favorite_stores(user_id, store_id) values ('999', 2)$$) = -1,
               'cannot add favorites for someone else');
select t.check(t.rows($$insert into news_likes(user_id) values ('00000000-0000-0000-0000-0000000000ee')$$) = 1,
               'anonymous user likes with auth id');
select t.check((select count(*) from news_likes) = 1, 'sees own like');
select t.check((select count(*) from reviews) = 1, 'only approved reviews are public');
select t.check(t.rows($$delete from reviews$$) = 0, 'cannot delete others reviews');
select t.as_user('00000000-0000-0000-0000-00000000000f');
select app_login('07500000004', 'custpass1');              -- customer, app id 4
select t.check(t.rows($$insert into favorite_stores(user_id, store_id) values ('4', 2)$$) = 1,
               'logged-in user adds favorite with app id');
select t.check(t.rows($$insert into reviews(store_id, user_id, rating) values (2, '4', 4)$$) = 1,
               'logged-in user writes review');
select t.check((select average_rating from dukan where id = 2) = 4, 'rating trigger still updates store');
select t.check(t.rows($$update reviews set rating = 1 where user_id = '4'$$) = 1, 'author edits own review');

select t.as_user('00000000-0000-0000-0000-00000000000d');
select app_login('07500000001', 'adminpass');
select t.check((select count(*) from reviews) = 3, 'admin sees all reviews');
select t.check(t.rows($$delete from reviews where is_approved = false$$) = 1, 'admin deletes reviews');

-- ── review reports (Google Play UGC) ─────────────────────────────
create temp table rr as select id::text as rid from reviews where store_id = 1 and user_id = '999';
grant select on rr to authenticated;
select t.as_user('00000000-0000-0000-0000-0000000000a1');
select t.check((select count(*) from sponsored_slides) = 1, 'guests see only live slides');
select app_sponsored_event((select id from sponsored_slides), 'view');
select app_sponsored_event((select id from sponsored_slides), 'click');
select t.check(t.rows($$update sponsored_slides set views = 999$$) = 0, 'guests cannot change counters directly');
select t.check(app_report_review((select rid from rr), 'offensive', 'جنێو') = 'ok', 'guest reports a review');
select t.check(app_report_review((select rid from rr), 'spam') = 'duplicate', 'same person cannot report twice');
select t.check(app_report_review((select rid from rr), 'nonsense') = 'invalid', 'unknown reason rejected');
select t.check(app_report_review('0', 'spam') = 'not_found', 'missing review rejected');
select t.check((select count(*) from review_reports) = 0, 'reporters cannot read reports');
select t.check(t.rows($$update review_reports set status = 'dismissed'$$) = 0, 'reporters cannot change reports');
select t.as_user('00000000-0000-0000-0000-0000000000a2');
select t.check(app_report_review((select rid from rr), 'false') = 'ok', 'second person reports');
select t.check((select count(*) from reviews where store_id = 1) = 1, 'review still visible after 2 reports');
select t.as_user('00000000-0000-0000-0000-0000000000a3');
select t.check(app_report_review((select rid from rr), 'spam') = 'ok', 'third person reports');
select t.check((select count(*) from reviews where store_id = 1) = 0, 'review hidden after 3 reports');
select t.as_user('00000000-0000-0000-0000-00000000000d');
select app_login('07500000001', 'adminpass');
select t.check((select count(*) from review_reports where status = 'open') = 3, 'admin reads reports');
select t.check(t.rows($$update review_reports set status = 'dismissed'$$) = 3, 'admin dismisses reports');
select t.check((select views = 1 and clicks = 1 from sponsored_slides where title = 'Live ad'), 'view and click counted');
select t.check((select views = 0 from sponsored_slides where title = 'Old ad'), 'expired slide not counted');

-- ── prayer times (admin still logged in) ─────────────────────────
select t.check(t.rows($$insert into prayer_times_official values
  ('07-11', '05:05', '06:30', '11:47', '14:37', '17:04', '18:15')$$) = 1, 'admin adds prayer day');
select t.check(t.rows($$insert into prayer_times_official values
  ('08-11', '05:06', '04:00', '11:47', '14:37', '17:04', '18:15')$$) = -2, 'times out of order rejected');
select t.check(t.rows($$insert into prayer_times_official values
  ('32-11', '05:05', '06:30', '11:47', '14:37', '17:04', '18:15')$$) = -2, 'bad day rejected');

select t.as_user('00000000-0000-0000-0000-0000000000ee');   -- guest
select t.check((select maghrib from prayer_times_official where day_month = '07-11') = '17:04', 'guest reads prayer times');
select t.check(t.rows($$update prayer_times_official set maghrib = '17:00'$$) = 0, 'guest cannot edit prayer times');
select t.check(t.rows($$insert into prayer_times_official values
  ('09-11', '05:07', '06:32', '11:47', '14:36', '17:02', '18:14')$$) = -1, 'guest cannot add prayer times');
select t.as_user('00000000-0000-0000-0000-00000000000d');

-- ── shared translations (admin logged in) ────────────────────────
reset role;
select translation_put('en', 'کەلار', 'Kalar');            -- as the Edge Function (service role)
select translation_put('en', 'کەلار', 'Other');            -- never overwrites
select t.check(translation_get('en', 'کەلار') = 'Kalar', 'stored translation is kept');
set role authenticated;
select t.check((select source_hash = md5('کەلار') from text_translations), 'hash generated');
select t.check(t.rows($$select translation_put('ar', 'x', 'y')$$) = -1, 'app users cannot call translation_put');
select t.check(t.rows($$update text_translations set translation = 'Kalar city', edited = true where source = 'کەلار'$$) = 1,
               'admin corrects a translation');
select t.check(t.rows($$insert into text_translations(lang, source, translation) values ('xx', 'a', 'b')$$) = -2,
               'unknown language rejected');
select t.as_user('00000000-0000-0000-0000-0000000000ee');   -- guest
select t.check((select translation from text_translations where lang = 'en' and source = 'کەلار') = 'Kalar city',
               'guest reads shared translations');
select t.check(t.rows($$update text_translations set translation = 'x'$$) = 0, 'guest cannot change translations');
select t.check(t.rows($$insert into text_translations(lang, source, translation) values ('ar', 'x', 'y')$$) = -1,
               'guest cannot add translations');
select t.as_user('00000000-0000-0000-0000-00000000000d');

select app_logout();
select t.check(app_role() = 'guest', 'logout clears the session');

-- ── Google sign-in ───────────────────────────────────────────────
select t.as_google('00000000-0000-0000-0000-0000000000a1', 'Ali@Gmail.com');
select t.check((select role from app_login_google()) = 'customer', 'google creates a customer');
select t.check(app_role() = 'customer', 'google session bound');
select t.check((select name from app_current_user()) = 'Ali Kalar', 'name from Google profile');
select t.as_google('00000000-0000-0000-0000-0000000000a2', 'ali@gmail.com');      -- another phone, same account
select t.check((select id from app_login_google('x')) = (select id from app_login_google()), 'same e-mail -> same account');
reset role;
select t.check((select count(*) from app_users where lower(email) = 'ali@gmail.com') = 1, 'no duplicate account');
update app_users set email = 'boss@gmail.com' where phone = '07500000001';         -- admin links a Google e-mail
set role authenticated;
select t.as_google('00000000-0000-0000-0000-0000000000a3', 'boss@gmail.com');
select t.check((select role from app_login_google()) = 'admin', 'linked admin keeps the admin role');
select t.check(app_delete_account() = 'admin_forbidden', 'admin cannot delete itself');
select t.as_google('00000000-0000-0000-0000-0000000000a4', 'x@gmail.com', true);   -- anonymous session
select t.check(not exists (select 1 from app_login_google()), 'anonymous session cannot use google login');
select t.as_user('00000000-0000-0000-0000-0000000000a5');
select set_config('test.jwt', '{"email":"y@gmail.com","app_metadata":{"provider":"email"}}', false);
select t.check(not exists (select 1 from app_login_google()), 'non-google login rejected');

-- delete account
select t.as_google('00000000-0000-0000-0000-0000000000a1', 'ali@gmail.com');
select app_login_google();
select t.check(t.rows($$insert into favorite_stores(user_id, store_id) values (app_user_id(), 1)$$) = 1, 'google user adds favorite');
select t.check(app_delete_account() = 'ok', 'customer deletes account');
select t.check(app_role() = 'guest', 'session gone after delete');
reset role;
select t.check(not exists (select 1 from app_users where lower(email) = 'ali@gmail.com'), 'account row deleted');
select t.check(not exists (select 1 from favorite_stores where user_id in (select id::text from app_users) is not true
                              and store_id = 1 and user_id not in ('999','4')), 'personal rows deleted');
set role authenticated;
select t.as_user('00000000-0000-0000-0000-0000000000a9');
select t.check(app_delete_account() = 'not_logged_in', 'guest cannot delete');

-- ── place suggestions + settings ─────────────────────────────────
select t.check(app_setting_on('place_suggestions_enabled'), 'suggestions on by default');
select t.check(t.rows($$insert into place_suggestions(name, latitude, longitude) values ('X', 34.6, 45.3)$$) = -1,
               'guest cannot suggest');
select t.check(t.rows($$update app_settings set value = 'false'$$) = 0, 'guest cannot toggle');
select t.as_user('00000000-0000-0000-0000-0000000000c1');
select app_login('07500000004', 'custpass1');                                       -- customer
select t.check(t.rows($$insert into place_suggestions(name, category, latitude, longitude) values ('دوکانی نوێ', 'بازاڕ', 34.61, 45.33)$$) = 1,
               'customer suggests a place');
select t.check(t.rows($$insert into place_suggestions(name, latitude, longitude, status) values ('Y', 34.6, 45.3, 'approved')$$) = -1,
               'cannot self-approve');
select t.check(t.rows($$update place_suggestions set status = 'approved'$$) = 0, 'customer cannot approve');
select t.check((select count(*) from place_suggestions) = 1, 'customer sees own suggestion');
select t.check(t.rows($$insert into place_suggestions(name) values ('no map point')$$) = -2, 'a new place needs a point on the map');
select t.check(t.rows($$insert into place_suggestions(name, dukan_id, phone) values ('ghost', 99999, '1')$$) = -1, 'only a real place can be corrected');
select t.check(t.rows($$insert into place_suggestions(name, dukan_id, phone) values ('fix', 1, '07700000000')$$) = 1, 'customer corrects a listed place');
select t.check(t.rows($$update dukan set phone = '1' where id = 1$$) <= 0, 'but cannot change the place directly');
select t.as_user('00000000-0000-0000-0000-0000000000c2');
select app_login('07500000001', 'adminpass');                                       -- admin
select t.check(t.rows($$update app_settings set value = 'false', updated_at = now() where key = 'place_suggestions_enabled'$$) = 1,
               'admin turns suggestions off');
select t.check((select count(*) from place_suggestions) >= 1, 'admin sees suggestions');
select t.check(t.rows($$update place_suggestions set status = 'approved', dukan_id = 1, reviewed_at = now()$$) = 2,
               'admin approves');
select t.as_user('00000000-0000-0000-0000-0000000000c1');
select t.check(t.rows($$insert into place_suggestions(name, latitude, longitude) values ('Z', 34.6, 45.3)$$) = -1,
               'no suggestions while turned off');
reset role;
update dukan set external_id = 'osm:node/1' where id = 1;
do $$ begin
  update dukan set external_id = 'osm:node/1' where id = 2;
  raise exception 'FAILED: same OSM place added twice';
exception when unique_violation then raise notice 'ok: same OSM place cannot be added twice';
end $$;
set role authenticated;

reset role;
insert into news_tickers(text_ku) values ('هەواڵی نوێ');
select t.check((select notified_at is null from news_tickers where text_ku = 'هەواڵی نوێ'), 'new breaking news is waiting for its push');
insert into complaints(user_id) values ('push-test');
select t.check((select notified_at is null from complaints where user_id = 'push-test'), 'new complaint is waiting for its push');
select t.check((select status_notified = status from complaints where user_id = 'push-test'), 'the citizen is not told about the initial status');
update complaints set status = 'completed' where user_id = 'push-test';
select t.check((select status_notified is distinct from status from complaints where user_id = 'push-test'), 'a status change is waiting for its push');
set role authenticated;

-- ── place claims («ئەم شوێنە هی منە») ───────────────────────────
select t.as_user('00000000-0000-0000-0000-0000000000e1');
select t.check(app_claim_place('2') = 'login', 'guests must log in to claim');
select app_login('07500000004', 'custpass1');                                       -- customer
select t.check(app_claim_place('2', 'من خاوەنیم') = 'ok', 'customer claims a place');
select t.check(app_claim_place('2') = 'duplicate', 'one pending claim per place');
select t.check(app_claim_place('999') = 'not_found', 'unknown place');
select t.check((select count(*) from place_claims) = 1, 'claimant sees own claim');
select t.check(app_review_claim((select id from place_claims limit 1), true) = 'forbidden', 'only admin approves');
select t.check((select count(*) from app_pending_claims()) = 0, 'non-admin cannot list claims');
select t.as_user('00000000-0000-0000-0000-0000000000e2');
select app_login('07500000001', 'adminpass');                                       -- admin
select t.check((select store_name from app_pending_claims() limit 1) = 'B', 'admin lists claims with place name');
select t.check(app_review_claim((select id from place_claims limit 1), true) = 'ok', 'admin approves');
reset role;
select t.check((select role = 'vendor' and is_approved and store_id = '2' from app_users where phone = '07500000004'),
               'approved claimant becomes the vendor of that place');
set role authenticated;

-- ── lost & found ─────────────────────────────────────────────────
reset role;
insert into app_settings(key, value) values ('lost_found', '{"phone": "0750 111 2222", "editor_phone": "0750 000 0003"}')
  on conflict (key) do update set value = excluded.value;
set role authenticated;
select t.as_user('00000000-0000-0000-0000-0000000000f1');
select t.check(not app_can_manage_lost_found(), 'guests cannot manage lost & found');
select t.check(t.rows($$insert into lost_items(kind, title) values ('lost', 'جزدان')$$) = -1, 'guests cannot post');
select app_login('07500000004', 'custpass1');                                       -- customer
select t.check(t.rows($$insert into lost_items(kind, title) values ('lost', 'جزدان')$$) = -1, 'customers cannot post');
select t.as_user('00000000-0000-0000-0000-0000000000f2');
select app_login('07500000003', 'deptpass1');                                       -- the chosen editor (by phone)
select t.check(app_can_manage_lost_found(), 'the chosen editor can manage');
select t.check(t.rows($$insert into lost_items(kind, category, title, contact_phone) values ('found', 'documents', 'ناسنامە', '07501112222')$$) = 1,
               'editor posts');
select t.check(t.rows($$insert into lost_items(kind, title, expires_at) values ('lost', 'کۆن', now() - interval '1 day')$$) = 1,
               'editor posts an expired item');
select t.check(t.rows($$update lost_items set status = 'resolved' where title = 'ناسنامە'$$) = 1, 'editor marks found');
select t.as_user('00000000-0000-0000-0000-0000000000f3');
select t.check((select count(*) from lost_items) = 1, 'citizens see only live items');
select t.check(t.rows($$delete from lost_items$$) = 0, 'citizens cannot delete');

-- ── API daily limits ─────────────────────────────────────────────
select t.as_user('00000000-0000-0000-0000-0000000000aa');
select t.check(app_rate_hit('places', 2, 100), 'first call allowed');
select t.check(app_rate_hit('places', 2, 100), 'second call allowed');
select t.check(not app_rate_hit('places', 2, 100), 'per-user limit reached');
select t.as_user('00000000-0000-0000-0000-0000000000ab');
select t.check(not app_rate_hit('places', 50, 2), 'global limit counts everyone');
select t.check(not app_rate_hit('other', 50, 100), 'unknown functions are refused');
select t.check(app_rate_hit('translate', 5, 5), 'limits are per function');
select t.check(not has_table_privilege('api_usage', 'select'), 'usage table is not readable by clients');

-- ── attachment cleanup ───────────────────────────────────────────
reset role;
select t.check((select count(*) from app_storage_refs('{"images": ["https://x.supabase.co/storage/v1/object/public/images/a.jpg", "https://x.supabase.co/storage/v1/object/public/complaints/v/1.m4a?t=1"], "other": "https://example.com/b.jpg"}'::jsonb)) = 2,
               'finds storage files in any column, ignores other links');
select t.check((select path from app_storage_refs('{"u": "https://x.supabase.co/storage/v1/object/public/complaints/v/1.m4a?t=1"}'::jsonb)) = 'v/1.m4a',
               'query string is not part of the path');
alter table news add column if not exists images jsonb;
insert into news(title, store_id, images) values ('img news', 1, '["https://x.supabase.co/storage/v1/object/public/images/shared.jpg"]');
select t.check(app_storage_in_use('images', 'shared.jpg'), 'a file used by a row is in use');
select t.check(not app_storage_in_use('images', 'nobody.jpg'), 'an unused file is free to delete');
delete from news where title = 'img news';
select t.check(not app_storage_in_use('images', 'shared.jpg'), 'after the delete the file is unused');
set role authenticated;

-- ── suspending a vendor (admin «ڕاگرتن») ─────────────────────────
reset role;
update app_users set role = 'vendor', is_approved = true, store_id = 1 where phone = '07500000002';
set role authenticated;
select t.as_user('00000000-0000-0000-0000-0000000000b1');
select app_login('07500000002', 'vendpass1');                                       -- vendor of store 1
select t.check(app_role() = 'vendor', 'vendor before suspension');
reset role;
update app_users set role = 'vendor_suspended', is_approved = false where phone = '07500000002';
set role authenticated;
select t.check(app_role() = 'vendor_suspended', 'open session loses vendor rights at once');
select t.check(t.rows($$update dukan set name = 'X' where id = 1$$) = 0, 'suspended vendor cannot edit the place');
reset role;
update app_users set role = 'vendor', is_approved = true where phone = '07500000002';
set role authenticated;
select t.check(app_role() = 'vendor', 'reactivated vendor gets rights back');
select t.check(t.rows($$update news set title = 'edited' where store_id = 1$$) >= 1, 'vendor edits own news');
select t.check(t.rows($$delete from news where store_id = 1$$) >= 1, 'vendor deletes own news');
select t.check(t.rows($$delete from news where store_id = 2$$) = 0, 'vendor cannot delete another place''s news');

-- ── old login functions are gone ─────────────────────────────────
select t.check(to_regprocedure('public.upgrade_user_password(text,text)') is null
           and to_regprocedure('public.get_user_for_login(text)') is null, 'old password functions are gone');

-- ── password guessing and changing the password ──────────────────
select t.as_user('00000000-0000-0000-0000-0000000009f1');
do $$ begin
  for i in 1..8 loop perform app_login('0750 000 0004', 'guess' || i); end loop;
end $$;
do $$ begin
  perform app_login('07500000004', 'custpass1');
  raise exception 'FAILED: login still open after 8 wrong passwords';
exception when raise_exception then
  if sqlerrm <> 'too_many_attempts' then raise; end if;
  raise notice 'ok: login is paused after 8 wrong passwords';
end $$;
select t.check((select role from app_login('07500000001', 'adminpass')) = 'admin', 'other accounts are not paused');
select t.check(t.rows($$select * from app_login_attempts$$) = -1, 'attempts are not readable');
reset role;
delete from app_login_attempts;
set role authenticated;

select t.as_user('00000000-0000-0000-0000-0000000009f2');
select t.check(app_change_password('x', 'newpass123') = 'not_logged_in', 'guest has no password to change');
select app_login('07500000004', 'custpass1');
select t.as_user('00000000-0000-0000-0000-0000000009f3');
select app_login('07500000004', 'custpass1');
select t.check(app_change_password('wrong', 'newpass123') = 'wrong_password', 'the old password is needed');
select t.check(app_change_password('custpass1', 'short') = 'invalid', 'new password needs 8 characters');
select t.check(app_change_password('custpass1', 'newpass123') = 'ok', 'password changed');
select t.check(app_user_id() = '4', 'this phone stays signed in');
select t.check((select id from app_login('07500000004', 'newpass123')) = '4', 'the new password works');
select t.check(not exists (select 1 from app_login('07500000004', 'custpass1')), 'the old password does not');
select t.as_user('00000000-0000-0000-0000-0000000009f2');
select t.check(app_role() = 'guest', 'other phones are signed out');

-- ── complaints: the server decides who and which status ──────────
select t.as_user('00000000-0000-0000-0000-0000000009f4');
select t.check(t.rows($$insert into complaints(user_id, status, client_ref) values ('4', 'completed', 'r1')$$) = 1, 'guest sends a complaint');
select t.check((select user_id = '00000000-0000-0000-0000-0000000009f4' and status = 'pending' from complaints where client_ref = 'r1'),
               'a guest cannot use another user or skip the queue');
do $$ begin
  insert into complaints(client_ref) values ('r1');
  raise exception 'FAILED: the same complaint was saved twice';
exception when unique_violation then raise notice 'ok: a re-sent complaint is saved once';
end $$;
do $$ begin
  for i in 1..25 loop insert into complaints(title) values ('spam'); end loop;
  raise exception 'FAILED: no daily limit';
exception when raise_exception then
  if sqlerrm <> 'too_many_complaints' then raise; end if;
  raise notice 'ok: 20 complaints a day';
end $$;
select t.check((select count(*) from favorite_stores
                 where user_id in ('4', '00000000-0000-0000-0000-0000000009f4')) = 0, 'favourites can be asked for with both ids');

-- ── vendor codes are private ─────────────────────────────────────
select t.check(not exists (select 1 from dukan where vendor_code is not null or password is not null), 'no vendor code in the public table');
select t.check((select count(*) from dukan_private) = 0, 'guest cannot read the codes');
select t.check(verify_vendor_code('2', '222') and not verify_vendor_code('2', '111'), 'the code is still checked');
select t.check(app_request_vendor('07509999999', 'vendpass99', '2', 'bad') = 'bad_code', 'wrong code refused');
select t.check(app_request_vendor('07509999999', 'vendpass99', '2', '222') = 'ok', 'right code accepted');
select app_login('07500000001', 'adminpass');
select t.check((select vendor_code from dukan_private where store_id = 2) = '222', 'admin reads the code');
select t.check(t.rows($$update dukan set vendor_code = 'NEW1' where id = 2$$) = 1, 'admin changes the code');
select t.check((select vendor_code from dukan_private where store_id = 2) = 'NEW1', 'the new code is saved privately');
select t.check(t.rows($$update dukan set vendor_code = '' where id = 2$$) = 1, 'old app versions save an empty code');
select t.check((select vendor_code from dukan_private where store_id = 2) = 'NEW1', 'and the code is kept');

-- ── breaking news expires ────────────────────────────────────────
reset role;
-- Supabase grants new tables to both API roles on its own
grant all on news_tickers to anon, authenticated;
grant all on all sequences in schema public to anon, authenticated;
set role authenticated;
insert into news_tickers(text_ku) values ('ticker new');
select t.check((select expires_at between now() + interval '2 days' and now() + interval '4 days' from news_tickers where text_ku = 'ticker new'),
               'breaking news ends after 3 days unless the admin says otherwise');
insert into news_tickers(text_ku, expires_at) values ('ticker old', now() - interval '1 hour'), ('ticker forever', null);
select t.as_user('00000000-0000-0000-0000-0000000009f5');
select t.check((select array_agg(text_ku order by text_ku) from news_tickers where text_ku like 'ticker%') = array['ticker forever', 'ticker new'],
               'expired breaking news is hidden from everyone');
select app_login('07500000001', 'adminpass');
select t.check((select count(*) from news_tickers where text_ku = 'ticker old') = 1, 'the admin still sees it');
update news_tickers set is_active = false where text_ku = 'ticker old';
update news_tickers set is_active = true where text_ku = 'ticker old';
select t.check((select expires_at > now() + interval '2 days' from news_tickers where text_ku = 'ticker old'), 'switching it on again gives 3 new days');

\echo 'ALL RLS TESTS PASSED'
