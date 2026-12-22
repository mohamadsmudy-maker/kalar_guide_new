-- ═══════════════════════════════════════════════════════════════════
-- ⏳ Kalar Guide — breaking news expires on its own
-- ═══════════════════════════════════════════════════════════════════
-- Run AFTER 20261125_breaking_news_push.sql. Safe to run more than once.
--
-- پێشتر هەواڵی «سبەینێ پشووە» دوای مانگێکیش وەک هەواڵی بەپەلە پیشان دەدرا،
-- چونکە تەنها ئەدمین دەیتوانی بیکوژێنێتەوە. ئێستا هەر هەواڵێک کاتی کۆتایی
-- هەیە (بنەڕەت: ٣ ڕۆژ). null = بێ کۆتایی.
-- ڕێگریی خوێندنەوەکە لە داتابەیسە، بۆیە ئەپی کۆنیش هەواڵی بەسەرچوو نابینێت.
-- ═══════════════════════════════════════════════════════════════════

do $$
begin
  if not exists (
    select 1 from information_schema.columns
     where table_schema = 'public' and table_name = 'news_tickers' and column_name = 'expires_at'
  ) then
    alter table public.news_tickers add column expires_at timestamptz;
    -- notified_at لەگەڵیدا پڕ دەکرێتەوە، تاکو ئەم گۆڕینە push بۆ هەواڵی کۆن نەنێرێت
    update public.news_tickers
       set expires_at = created_at + interval '3 days',
           notified_at = coalesce(notified_at, created_at);
    alter table public.news_tickers
      alter column expires_at set default (now() + interval '3 days');
  end if;
end $$;

drop policy if exists "read active tickers" on public.news_tickers;
create policy "read active tickers"
  on public.news_tickers for select
  using (is_active and (expires_at is null or expires_at > now()));

-- ئەدمین هەواڵێکی بەسەرچوو دووبارە چالاک دەکاتەوە → ٣ ڕۆژی نوێ
create or replace function public.renew_ticker_expiry()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.is_active and not old.is_active and new.expires_at <= now() then
    new.expires_at := now() + interval '3 days';
  end if;
  return new;
end $$;

revoke execute on function public.renew_ticker_expiry() from public, anon, authenticated;

drop trigger if exists renew_ticker_expiry on public.news_tickers;
create trigger renew_ticker_expiry
  before update on public.news_tickers
  for each row execute function public.renew_ticker_expiry();

-- 🔙 ROLLBACK
-- drop trigger renew_ticker_expiry on public.news_tickers;
-- drop function public.renew_ticker_expiry();
-- drop policy "read active tickers" on public.news_tickers;
-- create policy "read active tickers" on public.news_tickers for select using (is_active = true);
-- alter table public.news_tickers drop column expires_at;
