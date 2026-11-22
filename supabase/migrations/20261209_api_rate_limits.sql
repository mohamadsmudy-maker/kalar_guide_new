-- ═══════════════════════════════════════════════════════════════════
-- 🚦 Kalar Guide — daily limits for paid APIs (Google Places, Gemini)
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once.
--
-- Edge Functions پێش بانگکردنی Google Places یان Gemini بانگی
-- app_rate_hit() دەکەن. دوو سنوور هەیە:
--   • بۆ هەر بەکارهێنەرێک (auth.uid، میوانیش) لە ڕۆژێکدا
--   • بۆ هەموو بەکارهێنەران پێکەوە لە ڕۆژێکدا — ئەمە خەرجی هەرگیز لە
--     بڕی بێبەرامبەری Google تێناپەڕێنێت، تەنانەت ئەگەر کەسێک هەوڵی خراپ بدات.
-- ═══════════════════════════════════════════════════════════════════

create table if not exists public.api_usage (
  day    date not null default current_date,
  fn     text not null,
  caller text not null,
  hits   int  not null default 0,
  primary key (day, fn, caller)
);
alter table public.api_usage enable row level security;   -- هیچ policy نییە: تەنها لە ڕێگەی فەنکشنەکەوە
revoke all on public.api_usage from anon, authenticated;

-- true = ڕێگە پێدراوە (و ژمێردرا)، false = سنوور تەواو بوو
create or replace function public.app_rate_hit(p_fn text, p_per_user int, p_global int)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_caller text := coalesce(auth.uid()::text, 'anon');
  v_mine   int;
  v_all    int;
begin
  if p_fn is null or length(p_fn) > 40 then
    return false;
  end if;
  select coalesce(sum(hits), 0) into v_all from public.api_usage where day = current_date and fn = p_fn;
  if v_all >= p_global then
    return false;
  end if;
  insert into public.api_usage (day, fn, caller, hits) values (current_date, p_fn, v_caller, 1)
  on conflict (day, fn, caller) do update set hits = public.api_usage.hits + 1
  returning hits into v_mine;
  if v_mine > p_per_user then
    return false;
  end if;
  -- پاککردنەوەی ڕۆژە کۆنەکان (هەندێک جار)
  if random() < 0.01 then
    delete from public.api_usage where day < current_date - 14;
  end if;
  return true;
end;
$$;

revoke all on function public.app_rate_hit(text, int, int) from public;
grant execute on function public.app_rate_hit(text, int, int) to anon, authenticated;

-- Health check
select 'api_usage' as item, count(*) as rows from public.api_usage;
