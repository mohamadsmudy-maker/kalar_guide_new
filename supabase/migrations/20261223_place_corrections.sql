-- ═══════════════════════════════════════════════════════════════════
-- ✏️ Kalar Guide — citizens correct a place that is already listed
-- ═══════════════════════════════════════════════════════════════════
-- Run AFTER 20261115_places_sources.sql. Safe to run more than once.
--
-- پێشنیارێک کە dukan_id ی هەبێت و هێشتا «چاوەڕوان» بێت = ڕاستکردنەوەی
-- ئەو شوێنە (ژمارە، ناونیشان، ناو). تەنها ئەدمین دەتوانێت جێبەجێی بکات؛
-- هاوڵاتی ڕاستەوخۆ هیچ لە خشتەی dukan ناگۆڕێت.
-- ═══════════════════════════════════════════════════════════════════

-- ڕاستکردنەوە پێویستی بە شوێن لەسەر نەخشە نییە؛ شوێنی نوێ هێشتا پێویستییەتی
alter table public.place_suggestions alter column latitude  drop not null;
alter table public.place_suggestions alter column longitude drop not null;
do $$ begin
  alter table public.place_suggestions add constraint place_suggestions_has_location
    check (dukan_id is not null or (latitude is not null and longitude is not null));
exception when duplicate_object then null;
end $$;

drop policy if exists citizen_insert on public.place_suggestions;
create policy citizen_insert on public.place_suggestions for insert
  with check (
    public.app_user_id() is not null
    and suggested_by = public.app_user_id()
    and status = 'pending' and reviewed_at is null
    and (dukan_id is null
         or exists (select 1 from public.dukan d where d.id = place_suggestions.dukan_id))
    and public.app_setting_on('place_suggestions_enabled')
    and public.app_pending_suggestions() < 10);

-- 🔙 ROLLBACK
-- drop policy citizen_insert on public.place_suggestions;  -- then re-create it from 20261115_places_sources.sql
-- alter table public.place_suggestions drop constraint place_suggestions_has_location;
