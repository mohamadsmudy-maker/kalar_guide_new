-- ═══════════════════════════════════════════════════════════════════
-- 🔔 Kalar Guide — push webhooks (breaking news, neighborhood alerts)
-- ═══════════════════════════════════════════════════════════════════
-- Safe to run more than once. Already applied to production on 2026-11-22.
-- Replaces the manual «Database Webhook» steps: a trigger calls the Edge
-- Function with pg_net. Each function sends once per row (notified_at lock).
-- Skipped where pg_net (schema net) is not installed, e.g. local tests.
-- ═══════════════════════════════════════════════════════════════════

do $outer$
begin
  if to_regnamespace('net') is null then
    raise notice 'pg_net not installed: push webhooks skipped';
    return;
  end if;

  create or replace function public.app_push_webhook()
  returns trigger
  language plpgsql
  security definer
  set search_path = public
  as $fn$
  begin
    if (tg_table_name = 'news_tickers' and new.is_active and new.notified_at is null)
       or (tg_table_name = 'neighborhood_alerts' and new.notified_at is null) then
      perform net.http_post(
        url := 'https://krqrhrqtmcpwpcsxkaql.supabase.co/functions/v1/' || tg_argv[0],
        body := jsonb_build_object('type', tg_op, 'table', tg_table_name, 'record', jsonb_build_object('id', new.id)),
        params := '{}'::jsonb,
        headers := '{"Content-Type": "application/json"}'::jsonb,
        timeout_milliseconds := 10000
      );
    end if;
    return new;
  end;
  $fn$;

  revoke all on function public.app_push_webhook() from public, anon, authenticated;

  drop trigger if exists push_breaking_news on public.news_tickers;
  create trigger push_breaking_news
    after insert or update of text_ku, is_active on public.news_tickers
    for each row execute function public.app_push_webhook('send-breaking-news');

  drop trigger if exists push_neighborhood_alert on public.neighborhood_alerts;
  create trigger push_neighborhood_alert
    after insert on public.neighborhood_alerts
    for each row execute function public.app_push_webhook('send-neighborhood-alert');
end
$outer$;
