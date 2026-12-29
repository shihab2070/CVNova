-- ============================================================
-- CVNova — New template prices, ৳20–৳110 (low → high quality)
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent).
--
-- The price uses the same formula as js/pricing.js:
--   category base + layout bonus, clamped to 20–110.
--   ats 20, minimal 29, student 40, professional 54,
--   modern 64, academic 72, creative 84, executive 97.
-- Old prices (৳30–৳300) are replaced for every template row.
-- ============================================================

alter table public.template_prices drop constraint if exists template_prices_price_check;

update public.template_prices
set price = least(110, greatest(20,
  case category
    when 'ats' then 20
    when 'minimal' then 29
    when 'student' then 40
    when 'professional' then 54
    when 'modern' then 64
    when 'academic' then 72
    when 'creative' then 84
    when 'executive' then 97
    else 44
  end
  + case archetype
    when 'ats-pure' then 0
    when 'ats-table' then 0
    when 'europass' then 4
    when 'minimal-teal' then 4
    when 'classic-boxed' then 5
    when 'bd-table' then 6
    when 'sidebar-left' then 7
    when 'sidebar-right' then 7
    when 'timeline' then 8
    when 'sidebar-bars' then 9
    when 'sidebar-dark' then 10
    when 'banner-bd' then 11
    when 'banner-split' then 13
    else 5
  end
));

alter table public.template_prices add constraint template_prices_price_check check (price between 20 and 110);

-- Confirm: should show min 20 and max 110.
select min(price) as min_price, max(price) as max_price, count(*) as template_count from public.template_prices;
