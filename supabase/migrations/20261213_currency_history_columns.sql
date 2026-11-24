-- ═══════════════════════════════════════════════════════════════════
-- 🐛 Kalar Guide — currency price history: buy / sell columns
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once.
--
-- خشتەی currency_price_history لە production تەنها old_price/new_price ـی
-- هەبوو (new_price ناچار)، بەڵام ئەپەکە و app_update_currency_price
-- old_buy_price/new_buy_price/old_sell_price/new_sell_price دەنووسن. بۆیە
-- هەر نوێکردنەوەیەکی نرخی دراو هەڵەی دەدا و هیچ مێژوویەک تۆمار نەدەکرا.
-- ═══════════════════════════════════════════════════════════════════

alter table public.currency_price_history add column if not exists old_buy_price  numeric;
alter table public.currency_price_history add column if not exists new_buy_price  numeric;
alter table public.currency_price_history add column if not exists old_sell_price numeric;
alter table public.currency_price_history add column if not exists new_sell_price numeric;
alter table public.currency_price_history add column if not exists created_at timestamptz default now();

do $$
begin
  if exists (select 1 from information_schema.columns
              where table_schema = 'public' and table_name = 'currency_price_history'
                and column_name = 'new_price' and is_nullable = 'NO') then
    alter table public.currency_price_history alter column new_price drop not null;
  end if;
end $$;

-- Health check
select column_name, is_nullable from information_schema.columns
 where table_schema = 'public' and table_name = 'currency_price_history' order by ordinal_position;
