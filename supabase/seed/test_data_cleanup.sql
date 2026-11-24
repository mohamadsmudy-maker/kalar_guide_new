-- 🧹 Removes everything supabase/seed/test_data.sql added (and resets the
-- seeded stations' current prices to empty).
delete from public.fuel_price_history     where notes = 'داتای تاقیکاری';
delete from public.currency_price_history where notes = 'داتای تاقیکاری';
update public.dukan set fuel_prices = '{}'::jsonb     where id in (48, 49, 51);
update public.dukan set currency_prices = '{}'::jsonb where id in (98, 99, 100);
delete from public.events        where color = '#1E88E4';
delete from public.pharmacy_duty where note = 'تاقیکاری';
delete from public.waste_schedule where note = 'تاقیکاری';
delete from public.lost_items    where created_by = 'test-data';
