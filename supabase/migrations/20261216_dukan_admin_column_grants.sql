-- ═══════════════════════════════════════════════════════════════════
-- 🔑 Kalar Guide — ڕێگەی گۆڕینی prices_active و featured_until
-- ═══════════════════════════════════════════════════════════════════
-- dukan ڕێگەی UPDATE ـی ستوون بە ستوونە؛ ئەم دوو ستوونە دواتر زیادکران و
-- ڕێگەیان نەبوو → ئەدمین هەڵەی 403 ـی وەردەگرت («نەگۆڕدرا»).
-- پاراستن وەک خۆی دەمێنێت: RLS (owner_update) + trigger ـەکانی
-- dukan_guard_prices_active و dukan_guard_featured کە تەنها ئەدمین ڕێگە دەدەن.
-- Safe to run more than once.
-- ═══════════════════════════════════════════════════════════════════

grant update (prices_active, featured_until) on public.dukan to authenticated;

-- 🔙 ROLLBACK
-- revoke update (prices_active, featured_until) on public.dukan from authenticated;
