// js/pricing.js
// CVNova — template pricing (৳10–৳60 by design quality) + ৳5 service charge,
// price-tier filters, bKash payment details and the support link.

export const SERVICE_CHARGE = 5;
export const BKASH_NUMBER = '01307082141';
export const BKASH_NUMBER_FULL = '+8801307082141';
export const FACEBOOK_URL = 'https://www.facebook.com/cvnova123';

export const MIN_PRICE = 10;
export const MAX_PRICE = 60;

// Base price per template category (low → high quality)
const CATEGORY_BASE = {
  ats: 10,
  minimal: 16,
  student: 20,
  professional: 27,
  modern: 33,
  academic: 38,
  creative: 45,
  executive: 52
};

// Extra price for richer page structures
const ARCHETYPE_BONUS = {
  'ats-pure': 0, 'ats-table': 0, 'europass': 2, 'minimal-teal': 2,
  'classic-boxed': 3, 'bd-table': 3, 'sidebar-left': 4, 'sidebar-right': 4,
  'timeline': 4, 'sidebar-bars': 5, 'sidebar-dark': 6,
  'banner-bd': 6, 'banner-split': 8
};

// Old prices, before the ৳10–৳60 cut (they were ৳20–৳110).
// Shown crossed out in red beside the new price so the saving is clear.
const OLD_MIN_PRICE = 20;
const OLD_MAX_PRICE = 110;
const OLD_CATEGORY_BASE = {
  ats: 20,
  minimal: 29,
  student: 40,
  professional: 54,
  modern: 64,
  academic: 72,
  creative: 84,
  executive: 97
};
const OLD_ARCHETYPE_BONUS = {
  'ats-pure': 0, 'ats-table': 0, 'europass': 4, 'minimal-teal': 4,
  'classic-boxed': 5, 'bd-table': 6, 'sidebar-left': 7, 'sidebar-right': 7,
  'timeline': 8, 'sidebar-bars': 9, 'sidebar-dark': 10,
  'banner-bd': 11, 'banner-split': 13
};

const clamp = (n) => Math.max(MIN_PRICE, Math.min(MAX_PRICE, Math.round(n)));
const oldClamp = (n) => Math.max(OLD_MIN_PRICE, Math.min(OLD_MAX_PRICE, Math.round(n)));

/** Price (৳10–৳60) for a template, based only on its design value:
 *  category base + layout bonus. The database (template_prices) uses the same
 *  formula in supabase/template-prices-10-60.sql, so the shown price and the
 *  bKash amount always match. */
export function priceForTemplate(t) {
  if (!t) return MIN_PRICE;
  const base = CATEGORY_BASE[t.category] ?? 27;
  const arch = ARCHETYPE_BONUS[t.archetype] ?? 3;
  return clamp(base + arch);
}

/** Old price (৳20–৳110) for a template, from the same formula used before
 *  the price cut. Shown struck through in red next to the new price. */
export function oldPriceForTemplate(t) {
  if (!t) return OLD_MIN_PRICE;
  const base = OLD_CATEGORY_BASE[t.category] ?? 44;
  const arch = OLD_ARCHETYPE_BONUS[t.archetype] ?? 5;
  return oldClamp(base + arch);
}

/** Price after the user customizes the design (layout, font, photo, extras).
 *  Design changes are free now. The price depends only on the template
 *  (its DB template_prices value), so the shown price always equals the
 *  amount charged by the server. */
export function priceForDesign(t, design) {
  return priceForTemplate(t);
}

/** Full quote: design price + service charge = total payable. */
export function quote(t, design) {
  const price = design ? priceForDesign(t, design) : priceForTemplate(t);
  return { price, service: SERVICE_CHARGE, total: price + SERVICE_CHARGE };
}

export const taka = (n) => '৳' + Math.max(0, Math.round(Number(n) || 0));

/** Short label for cards: "৳82 + ৳5 service". */
export function priceLabel(t) {
  return `${taka(priceForTemplate(t))} + ${taka(SERVICE_CHARGE)} service`;
}

/** Full label: "৳87 total". */
export function totalLabel(t, design) {
  return taka(quote(t, design).total) + ' total';
}

/* ============================================================
   PRICE-TIER FILTERS — user picks a price, we show matching CVs
   ============================================================ */
export const PRICE_TIERS = [
  { id: 'all', label: 'All prices', min: MIN_PRICE, max: MAX_PRICE, short: 'All' },
  { id: 'p10', label: '৳10–৳20', min: 10, max: 20, short: '৳10–20' },
  { id: 'p20', label: '৳21–৳30', min: 21, max: 30, short: '৳21–30' },
  { id: 'p30', label: '৳31–৳40', min: 31, max: 40, short: '৳31–40' },
  { id: 'p40', label: '৳41–৳60', min: 41, max: 60, short: '৳41–60' }
];

export function tierById(id) {
  return PRICE_TIERS.find(t => t.id === id) || PRICE_TIERS[0];
}

/** True when the template price falls inside the chosen price tier. */
export function inPriceTier(template, tierId) {
  if (!tierId || tierId === 'all') return true;
  const tier = tierById(tierId);
  const p = priceForTemplate(template);
  return p >= tier.min && p <= tier.max;
}
