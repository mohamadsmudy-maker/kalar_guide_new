-- Minimal stand-in for the Supabase schema, used only by CI to test the
-- migrations on a plain Postgres. Not for production.
do $$ begin create role anon nologin; exception when duplicate_object then null; end $$;
do $$ begin create role authenticated nologin; exception when duplicate_object then null; end $$;
create schema auth; create schema extensions;
create extension if not exists pgcrypto with schema extensions;
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('test.uid', true), '')::uuid $$;
grant usage on schema auth, public, extensions to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
create function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('test.jwt', true), ''), '{}')::jsonb $$;
grant execute on function auth.jwt() to anon, authenticated;
create table app_users(id bigserial primary key, name text, phone text, password text, role text, is_approved boolean, store_id bigint, fcm_token text, created_at timestamptz default now());
create table dukan(id bigserial primary key, name text, phone text, category text, vendor_code text, fuel_prices jsonb, currency_prices jsonb);
create table news(id uuid primary key default gen_random_uuid(), title text, store_id bigint, views int default 0, likes int default 0);
create table store_services(id bigserial primary key, store_id bigint, name text);
create table products(id bigserial primary key, store_id bigint, name text);
create table currency_price_history(id bigserial primary key, station_id bigint, price numeric, currency_type text, old_buy_price numeric, new_buy_price numeric, old_sell_price numeric, new_sell_price numeric, updated_by_name text, notes text);
create table fuel_price_history(id bigserial primary key, station_id bigint, price numeric, fuel_type text, old_price numeric, new_price numeric, updated_by_name text, notes text);
create table departments(id bigserial primary key, name_ku text, user_phone text);
create table department_services(id bigserial primary key, department_id bigint, name text);
create table complaints(id bigserial primary key, user_id integer constraint complaints_user_id_fkey references app_users(id) on delete cascade, status text default 'pending', admin_notes text);
create table events(id bigserial primary key, title text, views int default 0);
create table gallery(id bigserial primary key, image_url text, title text, views int default 0, created_at timestamptz default now());
create table banners(id bigserial primary key, title text);
create table weather(id bigserial primary key, temp int);
create table main_categories(id bigserial primary key, name text);
create table reviews(id bigserial primary key, store_id bigint, user_id bigint constraint reviews_user_id_fkey references app_users(id) on delete set null, rating int, is_approved boolean default true);
alter table dukan add column average_rating numeric default 0;
create function refresh_rating() returns trigger language plpgsql as $f$
begin
  update dukan set average_rating = (select avg(rating) from reviews r where r.store_id = new.store_id) where id = new.store_id;
  return new;
end $f$;
create trigger reviews_rating after insert on reviews for each row execute function refresh_rating();
create table news_likes(id bigserial primary key, user_id text, news_id uuid);
create table news_favorites(id bigserial primary key, user_id text, news_id uuid);
create table favorite_stores(id bigserial primary key, user_id bigint constraint favorite_stores_user_id_fkey references app_users(id) on delete cascade, store_id bigint);
create table event_interests(id bigserial primary key, user_id text, event_id bigint);
create function increment_views(news_id uuid) returns void language sql as $$ update news set views = views + 1 where id = news_id $$;
create policy old_allow_all on banners for all using (true) with check (true);
alter table banners enable row level security;
grant all on all tables in schema public to anon, authenticated;
grant all on all sequences in schema public to anon, authenticated;

-- columns the live tables have and the statistics function reads
alter table complaints add column title text, add column created_at timestamptz default now(),
  add column updated_at timestamptz default now(), add column responsible_authority text,
  add column neighborhood_name text;
alter table dukan add column created_at timestamptz default now(), add column total_reviews int default 0;
create table active_users(device_id text primary key, language text, platform text,
  user_role text, last_seen timestamptz default now());

-- An older app_current_user with another return type already exists in the
-- real project; the migration must replace it.
create function app_current_user() returns json language sql as $$ select '{}'::json $$;
create function app_is_admin() returns integer language sql as $$ select 0 $$;

-- a pre-existing version with other parameter names (as on the live project)
create function public.app_update_currency_price(p_station_id bigint, p_currency text, p_buy numeric, p_sell numeric, p_notes text)
returns boolean language sql as $$ select true $$;

-- an unrelated older "translations" table (as on the live project)
create table translations(id bigserial primary key, key text, value text);

-- old login functions that are still on the live project; 20261218 removes them
create function upgrade_user_password(user_id_param text, new_hash_param text) returns boolean
language sql security definer as $$ update app_users set password = new_hash_param where id::text = user_id_param returning true $$;
create function get_user_for_login(phone_param text) returns table(password text)
language sql security definer as $$ select password from app_users where phone = phone_param $$;
