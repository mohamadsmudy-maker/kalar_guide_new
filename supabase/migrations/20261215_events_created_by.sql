-- 39) events.created_by
--
-- The admin event editor sends `created_by`, but the column did not exist,
-- so every insert/update of an event failed (PostgREST: unknown column)
-- and the app hid the error. Already applied to production.
alter table public.events add column if not exists created_by text;
