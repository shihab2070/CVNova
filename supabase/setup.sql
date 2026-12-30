-- ============================================================
-- CVNova — Complete Supabase setup (one file)
-- Run this whole file once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent). Old files supabase/admin-panel.sql and
-- supabase/login-records.sql are kept and still work on their own.
--
-- Includes: admin panel tables/RPCs (user access, download requests,
-- template prices) AND login records (email, login method, last login).
-- Passwords are NEVER stored here; Supabase Auth keeps them hashed.
-- ============================================================

-- ============================================================
-- PART 1 — Admin panel (from supabase/admin-panel.sql)
-- ============================================================

-- ============================================================
-- CVNova — Admin panel (user access + CV download approval)
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent).
-- ============================================================

-- 1. Tables ---------------------------------------------------

create table if not exists public.admin_users (
  email text primary key,
  created_at timestamptz not null default now()
);

create table if not exists public.user_access (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  status text not null default 'active' check (status in ('active', 'restricted', 'blocked')),
  blocked_until timestamptz,
  reason text,
  free_access boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by text
);

create table if not exists public.download_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  email text,
  user_name text,
  resume_name text not null default 'Resume',
  template_name text,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  admin_note text,
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by text,
  used_at timestamptz
);

alter table public.download_requests add column if not exists amount int;
alter table public.download_requests add column if not exists bkash_trx text;
alter table public.download_requests add column if not exists bkash_from text;

create unique index if not exists download_requests_trx_uidx
  on public.download_requests (bkash_trx) where bkash_trx is not null;

create index if not exists download_requests_user_idx on public.download_requests (user_id, created_at desc);
create index if not exists download_requests_status_idx on public.download_requests (status, created_at desc);

create table if not exists public.admin_logs (
  id bigserial primary key,
  admin_email text,
  action text not null,
  target_user_id uuid,
  target_email text,
  details jsonb,
  created_at timestamptz not null default now()
);

-- Lock the tables: only the security-definer functions below can read/write.
alter table public.admin_users enable row level security;
alter table public.user_access enable row level security;
alter table public.download_requests enable row level security;
alter table public.admin_logs enable row level security;

revoke all on public.admin_users from anon, authenticated;
revoke all on public.user_access from anon, authenticated;
revoke all on public.download_requests from anon, authenticated;
revoke all on public.admin_logs from anon, authenticated;
revoke all on sequence public.admin_logs_id_seq from anon, authenticated;

-- Authoritative template prices. The server (not the browser) decides the
-- amount: request_download() reads this table and ignores any client value.
create table if not exists public.template_prices (
  template_id text primary key,
  price int not null check (price between 10 and 60),
  archetype text not null,
  base_font text,
  category text,
  updated_at timestamptz not null default now()
);
-- Keep older installs in sync: add free_access column if missing.
alter table public.user_access add column if not exists free_access boolean not null default false;
-- Per-item free grants: {"cv":true,"templates":true,"appointment":true,"application":true}
alter table public.user_access add column if not exists free_items jsonb not null default '{}'::jsonb;

-- Keep older installs in sync with the ৳10–৳60 range.
alter table public.template_prices drop constraint if exists template_prices_price_check;
alter table public.template_prices add constraint template_prices_price_check check (price between 10 and 60);
alter table public.template_prices enable row level security;
revoke all on public.template_prices from anon, authenticated;

insert into public.template_prices (template_id, price, archetype, base_font, category) values
  ('aurora', 37, 'sidebar-left', 'inter', 'modern'),
  ('indigo-wave', 41, 'banner-split', 'plusjakarta', 'modern'),
  ('cobalt', 37, 'sidebar-right', 'librebaskerville', 'modern'),
  ('prism', 35, 'minimal-teal', 'spacegrotesk', 'modern'),
  ('slate', 36, 'classic-boxed', 'merriweather', 'modern'),
  ('nova', 37, 'timeline', 'poppins', 'modern'),
  ('vivid', 41, 'banner-split', 'outfit', 'modern'),
  ('lumen', 33, 'ats-pure', 'robotoslab', 'modern'),
  ('halo', 35, 'europass', 'ibmplex', 'modern'),
  ('apex', 36, 'bd-table', 'lora', 'modern'),
  ('orbit', 37, 'sidebar-right', 'montserrat', 'modern'),
  ('zenith', 39, 'banner-bd', 'manrope', 'modern'),
  ('drift', 35, 'minimal-teal', 'jetbrains', 'modern'),
  ('spectrum', 38, 'sidebar-bars', 'sourcesans', 'modern'),
  ('flux', 37, 'timeline', 'cormorant', 'modern'),
  ('nebula', 37, 'sidebar-left', 'dmsans', 'modern'),
  ('lattice-pro', 30, 'classic-boxed', 'playfair', 'professional'),
  ('corporate', 30, 'bd-table', 'inter', 'professional'),
  ('sterling', 33, 'banner-bd', 'plusjakarta', 'professional'),
  ('stockholm', 31, 'sidebar-left', 'librebaskerville', 'professional'),
  ('executive-line', 33, 'banner-bd', 'spacegrotesk', 'professional'),
  ('meridian', 30, 'bd-table', 'merriweather', 'professional'),
  ('vertex', 31, 'sidebar-right', 'poppins', 'professional'),
  ('portfolio-pro', 29, 'minimal-teal', 'outfit', 'professional'),
  ('classic-pro', 30, 'classic-boxed', 'robotoslab', 'professional'),
  ('summit', 33, 'banner-bd', 'ibmplex', 'professional'),
  ('chancery', 30, 'classic-boxed', 'lora', 'professional'),
  ('ledger', 30, 'bd-table', 'montserrat', 'professional'),
  ('regent', 31, 'sidebar-left', 'manrope', 'professional'),
  ('broadstreet', 33, 'banner-bd', 'jetbrains', 'professional'),
  ('whitespace', 16, 'ats-pure', 'sourcesans', 'minimal'),
  ('quill', 19, 'classic-boxed', 'cormorant', 'minimal'),
  ('muse', 18, 'minimal-teal', 'dmsans', 'minimal'),
  ('plain-mark', 16, 'ats-pure', 'playfair', 'minimal'),
  ('paper', 19, 'classic-boxed', 'inter', 'minimal'),
  ('ink', 16, 'ats-pure', 'plusjakarta', 'minimal'),
  ('quiet', 20, 'sidebar-left', 'librebaskerville', 'minimal'),
  ('serif', 18, 'europass', 'spacegrotesk', 'minimal'),
  ('air', 16, 'ats-pure', 'merriweather', 'minimal'),
  ('calm', 18, 'minimal-teal', 'poppins', 'minimal'),
  ('stone', 19, 'classic-boxed', 'outfit', 'minimal'),
  ('leaf', 20, 'sidebar-left', 'robotoslab', 'minimal'),
  ('sunset-pop', 47, 'minimal-teal', 'ibmplex', 'creative'),
  ('aurora-pop', 53, 'banner-split', 'lora', 'creative'),
  ('funky-bunch', 50, 'sidebar-bars', 'montserrat', 'creative'),
  ('palette', 49, 'sidebar-right', 'manrope', 'creative'),
  ('bold-studio', 53, 'banner-split', 'jetbrains', 'creative'),
  ('mosaic', 49, 'timeline', 'sourcesans', 'creative'),
  ('confetti', 53, 'banner-split', 'cormorant', 'creative'),
  ('bauhaus', 50, 'sidebar-bars', 'dmsans', 'creative'),
  ('inkwell', 48, 'classic-boxed', 'playfair', 'creative'),
  ('collage', 49, 'timeline', 'inter', 'creative'),
  ('wavelength', 53, 'banner-split', 'plusjakarta', 'creative'),
  ('neon-mint', 49, 'sidebar-right', 'librebaskerville', 'creative'),
  ('boardroom', 58, 'banner-bd', 'spacegrotesk', 'executive'),
  ('capstone', 55, 'bd-table', 'merriweather', 'executive'),
  ('director', 58, 'sidebar-dark', 'poppins', 'executive'),
  ('c-suite', 54, 'europass', 'outfit', 'executive'),
  ('legacy', 55, 'classic-boxed', 'robotoslab', 'executive'),
  ('chairman', 58, 'banner-bd', 'ibmplex', 'executive'),
  ('titan', 58, 'sidebar-dark', 'lora', 'executive'),
  ('pinnacle', 55, 'classic-boxed', 'montserrat', 'executive'),
  ('chancellor', 54, 'europass', 'manrope', 'executive'),
  ('magnate', 55, 'bd-table', 'jetbrains', 'executive'),
  ('fresh-grad', 22, 'minimal-teal', 'sourcesans', 'student'),
  ('campus-launch', 24, 'sidebar-left', 'cormorant', 'student'),
  ('newcomer', 24, 'timeline', 'dmsans', 'student'),
  ('intern', 20, 'ats-pure', 'playfair', 'student'),
  ('first-step', 23, 'classic-boxed', 'inter', 'student'),
  ('fresher', 24, 'sidebar-left', 'plusjakarta', 'student'),
  ('launchpad', 24, 'timeline', 'librebaskerville', 'student'),
  ('deans-list', 23, 'classic-boxed', 'spacegrotesk', 'student'),
  ('junior', 22, 'minimal-teal', 'merriweather', 'student'),
  ('pathfinder', 24, 'sidebar-left', 'poppins', 'student'),
  ('bright-start', 20, 'ats-pure', 'outfit', 'student'),
  ('campus-pro', 26, 'banner-bd', 'robotoslab', 'student'),
  ('scholar', 40, 'europass', 'ibmplex', 'academic'),
  ('researcher', 41, 'classic-boxed', 'lora', 'academic'),
  ('thesis', 41, 'bd-table', 'montserrat', 'academic'),
  ('dissertation', 41, 'classic-boxed', 'manrope', 'academic'),
  ('laureate', 40, 'europass', 'jetbrains', 'academic'),
  ('fellow', 42, 'sidebar-left', 'sourcesans', 'academic'),
  ('monograph', 41, 'bd-table', 'cormorant', 'academic'),
  ('syllabus', 41, 'classic-boxed', 'dmsans', 'academic'),
  ('tenure', 40, 'europass', 'playfair', 'academic'),
  ('citation', 38, 'ats-pure', 'inter', 'academic'),
  ('pure-ats', 10, 'ats-pure', 'plusjakarta', 'ats'),
  ('robot-ready', 10, 'ats-table', 'librebaskerville', 'ats'),
  ('bullet-proof', 13, 'classic-boxed', 'spacegrotesk', 'ats'),
  ('clear-text', 10, 'ats-pure', 'merriweather', 'ats'),
  ('keyword-pro', 10, 'ats-pure', 'poppins', 'ats'),
  ('recruiter', 13, 'classic-boxed', 'outfit', 'ats'),
  ('simple-scan', 10, 'ats-pure', 'robotoslab', 'ats'),
  ('plain-pro', 10, 'ats-table', 'ibmplex', 'ats'),
  ('fast-parse', 10, 'ats-pure', 'lora', 'ats'),
  ('core-ats', 10, 'ats-table', 'montserrat', 'ats'),
  ('applicant', 10, 'ats-pure', 'manrope', 'ats'),
  ('talent-scan', 13, 'classic-boxed', 'jetbrains', 'ats'),
  ('career-plain', 10, 'ats-pure', 'sourcesans', 'ats'),
  ('std-resume', 10, 'ats-table', 'cormorant', 'ats'),
  ('vertex-wave', 37, 'sidebar-left', 'dmsans', 'modern'),
  ('pulse', 37, 'timeline', 'playfair', 'modern'),
  ('beacon', 41, 'banner-split', 'inter', 'modern'),
  ('horizon', 35, 'minimal-teal', 'plusjakarta', 'modern'),
  ('quartz', 37, 'sidebar-right', 'librebaskerville', 'modern'),
  ('signal', 33, 'ats-pure', 'spacegrotesk', 'modern'),
  ('canvas-pro', 41, 'banner-split', 'merriweather', 'modern'),
  ('glacier', 35, 'europass', 'poppins', 'modern'),
  ('kinetic', 38, 'sidebar-bars', 'outfit', 'modern'),
  ('lucid', 36, 'classic-boxed', 'robotoslab', 'modern'),
  ('modular', 37, 'timeline', 'ibmplex', 'modern'),
  ('northstar', 37, 'sidebar-left', 'lora', 'modern'),
  ('polaris', 35, 'europass', 'montserrat', 'modern'),
  ('stripe-line', 36, 'bd-table', 'manrope', 'modern'),
  ('aldgate', 30, 'classic-boxed', 'jetbrains', 'professional'),
  ('archway', 30, 'bd-table', 'sourcesans', 'professional'),
  ('barrister', 33, 'banner-bd', 'cormorant', 'professional'),
  ('cambridge', 30, 'classic-boxed', 'dmsans', 'professional'),
  ('cardinal', 31, 'sidebar-left', 'playfair', 'professional'),
  ('charter', 29, 'europass', 'inter', 'professional'),
  ('civic', 30, 'bd-table', 'plusjakarta', 'professional'),
  ('clarendon', 30, 'classic-boxed', 'librebaskerville', 'professional'),
  ('concord', 33, 'banner-bd', 'spacegrotesk', 'professional'),
  ('cornwall', 31, 'sidebar-right', 'merriweather', 'professional'),
  ('guildhall', 30, 'classic-boxed', 'poppins', 'professional'),
  ('harvard-line', 33, 'banner-bd', 'outfit', 'professional'),
  ('jubilee', 30, 'bd-table', 'robotoslab', 'professional'),
  ('kensington', 31, 'sidebar-left', 'ibmplex', 'professional'),
  ('cotton', 16, 'ats-pure', 'lora', 'minimal'),
  ('dawn', 18, 'minimal-teal', 'montserrat', 'minimal'),
  ('fern', 19, 'classic-boxed', 'manrope', 'minimal'),
  ('linen', 18, 'europass', 'jetbrains', 'minimal'),
  ('mist', 16, 'ats-pure', 'sourcesans', 'minimal'),
  ('nordic', 20, 'sidebar-left', 'cormorant', 'minimal'),
  ('pebble', 19, 'classic-boxed', 'dmsans', 'minimal'),
  ('reed', 18, 'europass', 'playfair', 'minimal'),
  ('sage', 18, 'minimal-teal', 'inter', 'minimal'),
  ('still', 16, 'ats-pure', 'plusjakarta', 'minimal'),
  ('timber', 19, 'classic-boxed', 'librebaskerville', 'minimal'),
  ('willow', 20, 'sidebar-left', 'spacegrotesk', 'minimal'),
  ('artisan', 53, 'banner-split', 'merriweather', 'creative'),
  ('brushline', 47, 'minimal-teal', 'poppins', 'creative'),
  ('chroma', 50, 'sidebar-bars', 'outfit', 'creative'),
  ('doodle', 49, 'timeline', 'robotoslab', 'creative'),
  ('fresco', 48, 'classic-boxed', 'ibmplex', 'creative'),
  ('graffiti', 53, 'banner-split', 'lora', 'creative'),
  ('kairos', 49, 'sidebar-right', 'montserrat', 'creative'),
  ('lumen-pop', 49, 'timeline', 'manrope', 'creative'),
  ('mandala', 49, 'sidebar-left', 'jetbrains', 'creative'),
  ('papier', 47, 'europass', 'sourcesans', 'creative'),
  ('retro-print', 51, 'banner-bd', 'cormorant', 'creative'),
  ('studio-noir', 51, 'sidebar-dark', 'dmsans', 'creative'),
  ('boardroom-elite', 58, 'banner-bd', 'playfair', 'executive'),
  ('chair', 58, 'sidebar-dark', 'inter', 'executive'),
  ('chief', 54, 'europass', 'plusjakarta', 'executive'),
  ('echelon', 55, 'bd-table', 'librebaskerville', 'executive'),
  ('emeritus', 55, 'classic-boxed', 'spacegrotesk', 'executive'),
  ('grandee', 58, 'banner-bd', 'merriweather', 'executive'),
  ('helmsman', 56, 'sidebar-left', 'poppins', 'executive'),
  ('mandarin', 54, 'europass', 'outfit', 'executive'),
  ('premier', 55, 'bd-table', 'robotoslab', 'executive'),
  ('sovereign', 55, 'classic-boxed', 'ibmplex', 'executive'),
  ('apprentice', 23, 'classic-boxed', 'lora', 'student'),
  ('campus-ace', 22, 'minimal-teal', 'montserrat', 'student'),
  ('coed', 20, 'ats-pure', 'manrope', 'student'),
  ('college-pro', 24, 'sidebar-left', 'jetbrains', 'student'),
  ('freshman', 24, 'timeline', 'sourcesans', 'student'),
  ('grad-launch', 22, 'minimal-teal', 'cormorant', 'student'),
  ('headstart', 20, 'ats-pure', 'dmsans', 'student'),
  ('junior-pro', 26, 'banner-bd', 'playfair', 'student'),
  ('major', 23, 'classic-boxed', 'inter', 'student'),
  ('next-step', 24, 'sidebar-left', 'plusjakarta', 'student'),
  ('rookie', 24, 'timeline', 'librebaskerville', 'student'),
  ('scholar-start', 22, 'europass', 'spacegrotesk', 'student'),
  ('trainee', 20, 'ats-table', 'merriweather', 'student'),
  ('uni-starter', 23, 'classic-boxed', 'poppins', 'student'),
  ('citation-pro', 41, 'classic-boxed', 'outfit', 'academic'),
  ('dissertation-pro', 41, 'bd-table', 'robotoslab', 'academic'),
  ('lecturer', 40, 'europass', 'ibmplex', 'academic'),
  ('postdoc', 42, 'sidebar-left', 'lora', 'academic'),
  ('professor', 41, 'classic-boxed', 'montserrat', 'academic'),
  ('publication', 41, 'bd-table', 'manrope', 'academic'),
  ('research-pro', 40, 'europass', 'jetbrains', 'academic'),
  ('scholar-pro', 41, 'classic-boxed', 'sourcesans', 'academic'),
  ('thesis-pro', 38, 'ats-pure', 'cormorant', 'academic'),
  ('university', 40, 'europass', 'dmsans', 'academic'),
  ('ats-essential', 10, 'ats-pure', 'playfair', 'ats'),
  ('ats-first', 10, 'ats-table', 'inter', 'ats'),
  ('ats-ready', 10, 'ats-pure', 'plusjakarta', 'ats'),
  ('ats-standard', 10, 'ats-table', 'librebaskerville', 'ats'),
  ('ats-select', 10, 'ats-pure', 'spacegrotesk', 'ats'),
  ('ats-simple', 10, 'ats-pure', 'merriweather', 'ats'),
  ('ats-smart', 10, 'ats-pure', 'poppins', 'ats'),
  ('ats-sure', 13, 'classic-boxed', 'outfit', 'ats'),
  ('ats-trust', 10, 'ats-table', 'robotoslab', 'ats'),
  ('clean-track', 10, 'ats-pure', 'ibmplex', 'ats'),
  ('hire-ready', 13, 'classic-boxed', 'lora', 'ats'),
  ('plain-scan', 10, 'ats-pure', 'montserrat', 'ats'),
  ('resume-base', 10, 'ats-table', 'manrope', 'ats'),
  ('scan-pro', 10, 'ats-pure', 'jetbrains', 'ats')
on conflict (template_id) do update
  set price = excluded.price,
      archetype = excluded.archetype,
      base_font = excluded.base_font,
      category = excluded.category,
      updated_at = now();

-- 2. Helpers --------------------------------------------------

create or replace function public.current_email()
returns text
language sql
stable
security definer
set search_path = public, auth
as $$
  select coalesce(
    nullif(auth.jwt() ->> 'email', ''),
    (select u.email from auth.users u where u.id = auth.uid())
  );
$$;

-- Owner emails are always admin. More admins can be added in public.admin_users.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, auth
as $$
  select auth.uid() is not null and (
    lower(coalesce(public.current_email(), '')) = 'mdshihabshak62@gmail.com'
    or exists (
      select 1 from public.admin_users a
      where lower(a.email) = lower(public.current_email())
    )
  );
$$;

-- Creates the access row for a user if missing, and lifts an expired block.
create or replace function public.sync_user_access(p_user_id uuid, p_email text, p_full_name text)
returns public.user_access
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  rec public.user_access;
begin
  insert into public.user_access (user_id, email, full_name)
  values (p_user_id, p_email, p_full_name)
  on conflict (user_id) do update
    set email = coalesce(excluded.email, user_access.email),
        full_name = coalesce(nullif(excluded.full_name, ''), user_access.full_name);

  select * into rec from public.user_access where user_id = p_user_id;

  if rec.status = 'blocked' and rec.blocked_until is not null and rec.blocked_until <= now() then
    update public.user_access
       set status = 'active',
           blocked_until = null,
           reason = null,
           updated_at = now(),
           updated_by = 'auto-unblock'
     where user_id = p_user_id
    returning * into rec;
  end if;

  return rec;
end;
$$;

-- 3. User RPCs ------------------------------------------------

-- Current user's effective status (block auto-lifts when blocked_until passes).
create or replace function public.get_my_access()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  v_is_admin boolean;
  v_pending int := 0;
begin
  if v_uid is null then
    return jsonb_build_object('authenticated', false);
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  v_is_admin := public.is_admin();

  if v_is_admin then
    select count(*) into v_pending
      from public.download_requests
     where status = 'pending';
  end if;

  return jsonb_build_object(
    'authenticated', true,
    'user_id', v_uid,
    'email', v_email,
    'status', rec.status,
    'blocked_until', rec.blocked_until,
    'reason', rec.reason,
    'free_access', (coalesce(rec.free_access, false) or v_is_admin),
    'free_items', case when v_is_admin
      then '{"cv":true,"templates":true,"appointment":true,"application":true}'::jsonb
      else coalesce(rec.free_items, '{}'::jsonb) end,
    'is_admin', v_is_admin,
    'pending_requests', v_pending,
    'server_now', now()
  );
end;
$$;

-- Server-side price calculator. Mirrors js/pricing.js priceForDesign().
-- The browser sends only the template id and the design choices (layout,
-- font, photo). The price is looked up in public.template_prices and the
-- amount is computed here — a tampered amount from the browser is ignored.
create or replace function public.calc_download_quote(p_template_id text, p_design jsonb default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  tpl public.template_prices;
  v_price int;
begin
  -- The price comes ONLY from public.template_prices. The client design JSON
  -- (archetype, font, photoShow, extraSections ...) is ignored, so design
  -- changes made in the browser never change the amount.
  select * into tpl from public.template_prices where template_id = coalesce(p_template_id, '');
  if tpl.template_id is null then
    return jsonb_build_object('valid', false, 'error', 'invalid_template');
  end if;

  v_price := greatest(10, least(60, tpl.price));

  return jsonb_build_object(
    'valid', true,
    'template_id', tpl.template_id,
    'price', v_price,
    'service', 5,
    'total', v_price + 5
  );
end;
$$;

-- User asks admin to approve a download. A bKash payment (TrxID) is required
-- before a new request is created. The amount is ALWAYS calculated on the
-- server from the template + design; there is no amount parameter.
drop function if exists public.request_download(text, text);
drop function if exists public.request_download(text, text, int, text, text);

create or replace function public.request_download(
  p_resume_name text,
  p_template_name text default null,
  p_template_id text default null,
  p_design jsonb default null,
  p_bkash_trx text default null,
  p_bkash_from text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  req public.download_requests;
  v_resume text := left(coalesce(nullif(trim(p_resume_name), ''), 'Resume'), 120);
  v_tpl text := left(coalesce(nullif(trim(p_template_name), ''), ''), 80);
  v_trx text := upper(regexp_replace(coalesce(p_bkash_trx, ''), '\s+', '', 'g'));
  v_from text := left(nullif(regexp_replace(coalesce(p_bkash_from, ''), '\s+', '', 'g'), ''), 20);
  v_quote jsonb;
  v_amount int;
  v_recent int := 0;
  v_free boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  v_free := coalesce(rec.free_access, false) or public.is_admin();

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  -- Reuse an approved request that was not used yet (same resume name).
  select * into req from public.download_requests
   where user_id = v_uid and resume_name = v_resume
     and status = 'approved' and used_at is null
   order by decided_at desc nulls last
   limit 1;
  if found then
    return jsonb_build_object('ok', true, 'id', req.id, 'status', 'approved', 'reused', true,
      'amount', req.amount, 'price', greatest(0, coalesce(req.amount, 5) - 5), 'service', 5);
  end if;

  -- Per-item free access (CV / paid templates) is checked BEFORE the TrxID
  -- check, so a user with free items never has to pay.
  if not v_free then
    v_free := coalesce((rec.free_items ->> 'cv')::boolean, false)
           or coalesce((rec.free_items ->> 'templates')::boolean, false);
  end if;

  if not v_free then
    -- A new request needs a valid bKash TrxID.
    if v_trx = '' then
      return jsonb_build_object('ok', false, 'error', 'payment_required');
    end if;
    if v_trx !~ '^[A-Z0-9]{6,30}$' then
      return jsonb_build_object('ok', false, 'error', 'invalid_trx');
    end if;

    -- Same TrxID can only be submitted once.
    if exists (select 1 from public.download_requests d where d.bkash_trx = v_trx) then
      return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
    end if;
  end if;

  -- Simple rate limit: stop spam and bot floods (max 6 requests per 15 minutes).
  -- Free downloads (admin / free access) are not limited.
  if not v_free then
    select count(*) into v_recent
      from public.download_requests
     where user_id = v_uid and created_at > now() - interval '15 minutes';
    if v_recent >= 6 then
      return jsonb_build_object('ok', false, 'error', 'rate_limited');
    end if;
  end if;

  if v_free then
    v_amount := 0;
  else
    -- Server-side amount (client amount is never trusted).
    v_quote := public.calc_download_quote(p_template_id, p_design);
    if not coalesce((v_quote ->> 'valid')::boolean, false) then
      return jsonb_build_object('ok', false, 'error', 'invalid_template');
    end if;
    v_amount := (v_quote ->> 'total')::int;
  end if;

  begin
    if v_free then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tpl, 0, nullif(v_trx, ''), v_from,
         'approved', 'Free access granted by admin', now(), 'admin-free')
      returning * into req;
    else
      insert into public.download_requests (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from)
      values (v_uid, v_email, v_name, v_resume, v_tpl, v_amount, v_trx, v_from)
      returning * into req;
    end if;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
  end;

  if v_free then
    return jsonb_build_object('ok', true, 'id', req.id, 'status', 'approved', 'reused', false,
      'amount', 0, 'price', 0, 'service', 0, 'free', true);
  end if;

  return jsonb_build_object('ok', true, 'id', req.id, 'status', 'pending', 'reused', false,
    'amount', v_amount, 'price', v_amount - 5, 'service', 5);
end;
$$;

-- Current state of one of the caller's own requests (used for polling).
create or replace function public.get_my_download_request(p_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, auth
as $$
  select jsonb_build_object(
    'id', r.id,
    'status', r.status,
    'admin_note', coalesce(r.admin_note, ''),
    'resume_name', r.resume_name,
    'created_at', r.created_at,
    'decided_at', r.decided_at,
    'used', r.used_at is not null
  )
  from public.download_requests r
  where r.id = p_id and r.user_id = auth.uid();
$$;

-- Marks an approved request as used. Re-checks access before allowing the download.
create or replace function public.complete_download(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  req public.download_requests;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  update public.download_requests
     set used_at = now()
   where id = p_id and user_id = v_uid and status = 'approved' and used_at is null
  returning * into req;

  if req.id is null then
    return jsonb_build_object('ok', false, 'error', 'not_approved');
  end if;

  return jsonb_build_object('ok', true);
end;
$$;

-- 4. Admin RPCs (admin email check inside every function) -----

drop function if exists public.admin_list_users();

create or replace function public.admin_list_users()
returns table (
  user_id uuid,
  email text,
  full_name text,
  status text,
  blocked_until timestamptz,
  reason text,
  free_access boolean,
  free_items jsonb,
  joined_at timestamptz,
  last_sign_in_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    u.id as user_id,
    u.email::text as email,
    coalesce(nullif(u.raw_user_meta_data ->> 'full_name', ''), nullif(u.raw_user_meta_data ->> 'name', ''), '')::text as full_name,
    case
      when ua.status = 'blocked' and ua.blocked_until is not null and ua.blocked_until <= now() then 'active'
      else coalesce(ua.status, 'active')
    end as status,
    case
      when ua.status = 'blocked' and (ua.blocked_until is null or ua.blocked_until > now()) then ua.blocked_until
      else null
    end as blocked_until,
    case
      when ua.status = 'blocked' and (ua.blocked_until is null or ua.blocked_until > now()) then coalesce(ua.reason, '')
      when ua.status = 'restricted' then coalesce(ua.reason, '')
      else ''
    end as reason,
    coalesce(ua.free_access, false) as free_access,
    coalesce(ua.free_items, '{}'::jsonb) as free_items,
    u.created_at as joined_at,
    u.last_sign_in_at,
    ua.updated_at
  from auth.users u
  left join public.user_access ua on ua.user_id = u.id
  order by
    case
      when ua.status = 'blocked' and (ua.blocked_until is null or ua.blocked_until > now()) then 0
      when ua.status = 'restricted' then 1
      else 2
    end,
    u.created_at desc;
end;
$$;

drop function if exists public.admin_list_requests(text, int);

create or replace function public.admin_list_requests(p_status text default null, p_limit int default 200)
returns table (
  id uuid,
  user_id uuid,
  email text,
  user_name text,
  resume_name text,
  template_name text,
  status text,
  admin_note text,
  created_at timestamptz,
  decided_at timestamptz,
  decided_by text,
  used_at timestamptz,
  amount int,
  bkash_trx text,
  bkash_from text
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    r.id,
    r.user_id,
    coalesce(r.email, '')::text as email,
    coalesce(r.user_name, '')::text as user_name,
    r.resume_name,
    coalesce(r.template_name, '')::text as template_name,
    r.status,
    coalesce(r.admin_note, '')::text as admin_note,
    r.created_at,
    r.decided_at,
    coalesce(r.decided_by, '')::text as decided_by,
    r.used_at,
    r.amount,
    r.bkash_trx,
    r.bkash_from
  from public.download_requests r
  where p_status is null or p_status = '' or r.status = p_status
  order by (r.status = 'pending') desc, r.created_at desc
  limit least(coalesce(p_limit, 200), 500);
end;
$$;

create or replace function public.admin_set_status(
  p_user_id uuid,
  p_status text,
  p_until timestamptz default null,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_until timestamptz;
  v_reason text;
  v_email text;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  if p_status not in ('active', 'restricted', 'blocked') then
    raise exception 'Invalid status';
  end if;

  if p_user_id = auth.uid() then
    raise exception 'You cannot change your own access status';
  end if;

  if p_status = 'blocked' then
    v_until := p_until;
    if v_until is not null and v_until <= now() then
      raise exception 'Unblock time must be in the future';
    end if;
  else
    v_until := null;
  end if;

  v_reason := nullif(left(trim(coalesce(p_reason, '')), 300), '');
  if p_status = 'active' then
    v_reason := null;
  end if;

  insert into public.user_access (user_id, email, full_name, status, blocked_until, reason, updated_at, updated_by)
  select u.id,
         u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
         p_status, v_until, v_reason, now(), v_admin
    from auth.users u
   where u.id = p_user_id
  on conflict (user_id) do update
    set status = excluded.status,
        blocked_until = excluded.blocked_until,
        reason = excluded.reason,
        updated_at = now(),
        updated_by = v_admin;

  if not found then
    raise exception 'User not found';
  end if;

  select u.email into v_email from auth.users u where u.id = p_user_id;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'set_status', p_user_id, v_email,
          jsonb_build_object('status', p_status, 'blocked_until', v_until, 'reason', v_reason));

  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'status', p_status,
    'blocked_until', v_until, 'reason', coalesce(v_reason, ''));
end;
$$;


create or replace function public.admin_grant_free_access(
  p_user_id uuid,
  p_free boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_email text;
  v_free boolean := coalesce(p_free, false);
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  if p_user_id = auth.uid() then
    -- allow admin to grant themselves too; no restriction
    null;
  end if;

  select u.email into v_email from auth.users u where u.id = p_user_id;
  if v_email is null then
    raise exception 'User not found';
  end if;

  insert into public.user_access (user_id, email, full_name, status, free_access, free_items, updated_at, updated_by)
  select u.id, u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
         'active', v_free,
         case when v_free then '{"cv":true,"templates":true,"appointment":true,"application":true}'::jsonb else '{}'::jsonb end,
         now(), v_admin
    from auth.users u
   where u.id = p_user_id
  on conflict (user_id) do update
    set free_access = excluded.free_access,
        free_items = excluded.free_items,
        updated_at = now(),
        updated_by = v_admin;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'grant_free_access', p_user_id, v_email,
          jsonb_build_object('free_access', v_free));

  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'free_access', v_free);
end;
$$;

create or replace function public.admin_set_free_items(
  p_user_id uuid,
  p_items jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_email text;
  v_items jsonb;
  v_all boolean;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select u.email into v_email from auth.users u where u.id = p_user_id;
  if v_email is null then
    raise exception 'User not found';
  end if;

  v_items := jsonb_build_object(
    'cv', coalesce((p_items ->> 'cv')::boolean, false),
    'templates', coalesce((p_items ->> 'templates')::boolean, false),
    'appointment', coalesce((p_items ->> 'appointment')::boolean, false),
    'application', coalesce((p_items ->> 'application')::boolean, false)
  );
  v_all := coalesce((v_items ->> 'cv')::boolean, false)
       and coalesce((v_items ->> 'templates')::boolean, false)
       and coalesce((v_items ->> 'appointment')::boolean, false)
       and coalesce((v_items ->> 'application')::boolean, false);

  insert into public.user_access (user_id, email, full_name, status, free_access, free_items, updated_at, updated_by)
  select u.id, u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
         'active', v_all, v_items, now(), v_admin
    from auth.users u
   where u.id = p_user_id
  on conflict (user_id) do update
    set free_access = excluded.free_access,
        free_items = excluded.free_items,
        updated_at = now(),
        updated_by = v_admin;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'set_free_items', p_user_id, v_email, v_items);

  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'free_access', v_all, 'free_items', v_items);
end;
$$;

create or replace function public.admin_decide_request(
  p_id uuid,
  p_decision text,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_note text := nullif(left(trim(coalesce(p_note, '')), 300), '');
  req public.download_requests;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  if p_decision not in ('approved', 'rejected') then
    raise exception 'Invalid decision';
  end if;

  update public.download_requests r
     set status = p_decision,
         admin_note = v_note,
         decided_at = now(),
         decided_by = v_admin
   where r.id = p_id and r.status = 'pending'
  returning * into req;

  if req.id is null then
    raise exception 'Request not found or already decided';
  end if;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'decide_request', req.user_id, req.email,
          jsonb_build_object('request_id', req.id, 'decision', p_decision,
                             'resume_name', req.resume_name, 'note', v_note));

  return jsonb_build_object('ok', true, 'id', req.id, 'status', p_decision);
end;
$$;

-- 5. Permissions ----------------------------------------------
-- Internal helpers: not callable directly by site visitors.
revoke all on function public.current_email() from public, anon, authenticated;
revoke all on function public.is_admin() from public, anon, authenticated;
-- Storage policies (Photo vault) run as the signed-in admin and call is_admin().
-- Keep EXECUTE for authenticated, or preview/download fails with
-- "permission denied for function is_admin".
grant execute on function public.is_admin() to authenticated;
revoke all on function public.sync_user_access(uuid, text, text) from public, anon, authenticated;
revoke all on function public.calc_download_quote(text, jsonb) from public, anon, authenticated;

-- Signed-in users only.
revoke all on function public.get_my_access() from public, anon;
revoke all on function public.request_download(text, text, text, jsonb, text, text) from public, anon;
revoke all on function public.get_my_download_request(uuid) from public, anon;
revoke all on function public.complete_download(uuid) from public, anon;
grant execute on function public.get_my_access() to authenticated;
grant execute on function public.request_download(text, text, text, jsonb, text, text) to authenticated;
grant execute on function public.get_my_download_request(uuid) to authenticated;
grant execute on function public.complete_download(uuid) to authenticated;

-- Admin RPCs: signed-in users may call them, but each function checks is_admin().
revoke all on function public.admin_list_users() from public, anon;
revoke all on function public.admin_list_requests(text, int) from public, anon;
revoke all on function public.admin_set_status(uuid, text, timestamptz, text) from public, anon;
revoke all on function public.admin_decide_request(uuid, text, text) from public, anon;
grant execute on function public.admin_list_users() to authenticated;
grant execute on function public.admin_list_requests(text, int) to authenticated;
grant execute on function public.admin_set_status(uuid, text, timestamptz, text) to authenticated;
grant execute on function public.admin_decide_request(uuid, text, text) to authenticated;
grant execute on function public.admin_grant_free_access(uuid, boolean) to authenticated;
revoke all on function public.admin_set_free_items(uuid, jsonb) from public, anon;
grant execute on function public.admin_set_free_items(uuid, jsonb) to authenticated;

-- 6. Your admin email -----------------------------------------
-- Run this whole file once in Supabase SQL Editor. The owner email below
-- is always admin (also hard-coded in public.is_admin()).
-- To add another admin later, run:
--   insert into public.admin_users(email) values ('second-admin@example.com') on conflict do nothing;
insert into public.admin_users (email) values
  ('mdshihabshak62@gmail.com')
on conflict do nothing;


-- 7. Payment details (bKash) --------------------------------
-- Users pay the shown price + 5 taka service charge to bKash
-- +8801307082141, then submit the TrxID. The admin checks bKash
-- and clicks Accept. The PDF opens only after Accept.
-- The owner email above becomes admin automatically when it
-- signs in with that email (see public.is_admin()).

-- Ask PostgREST (the Supabase API) to reload function signatures now.
notify pgrst, 'reload schema';

-- ============================================================

-- PART 2 — Login records + admin login list (from supabase/login-records.sql)

-- ============================================================


-- ============================================================
-- CVNova — Login records (email / Google / Facebook login info)
-- Run supabase/admin-panel.sql first, then this file in
-- Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent).
--
-- What is saved: email, full name, avatar, login method
-- (email / google / facebook) and the Facebook or Google user ID.
-- Passwords are NEVER saved here. Supabase Auth already stores a
-- secure one-way hash of each password in auth.users.
-- ============================================================

create table if not exists public.login_records (
  id bigserial primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  email text,
  full_name text,
  avatar_url text,
  provider text not null default 'email',
  provider_id text,
  logged_in_at timestamptz not null default now()
);

create index if not exists login_records_user_idx on public.login_records (user_id, logged_in_at desc);

alter table public.login_records enable row level security;
revoke all on public.login_records from anon, authenticated;
revoke all on sequence public.login_records_id_seq from anon, authenticated;

-- Saves one login record for the signed-in user.
-- All values are read from auth.users / auth.identities on the server.
create or replace function public.record_login()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_name text;
  v_avatar text;
  v_provider text;
  v_pid text;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
         coalesce(u.raw_user_meta_data ->> 'avatar_url', ''),
         coalesce(u.raw_app_meta_data ->> 'provider', 'email')
    into v_email, v_name, v_avatar, v_provider
    from auth.users u
   where u.id = v_uid;

  select i.provider_id::text
    into v_pid
    from auth.identities i
   where i.user_id = v_uid and i.provider = v_provider
   limit 1;

  insert into public.login_records (user_id, email, full_name, avatar_url, provider, provider_id)
  values (v_uid, v_email, v_name, v_avatar, v_provider, v_pid);

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.record_login() from public, anon;
grant execute on function public.record_login() to authenticated;

-- Admin panel list: every user with email, login method and last login time.
-- Needs public.is_admin() from supabase/admin-panel.sql, so run that file first.
create or replace function public.admin_list_logins(p_limit int default 300)
returns table (
  user_id uuid,
  email text,
  full_name text,
  provider text,
  provider_id text,
  login_count bigint,
  last_login_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    u.id as user_id,
    u.email::text as email,
    coalesce(nullif(u.raw_user_meta_data ->> 'full_name', ''), nullif(u.raw_user_meta_data ->> 'name', ''), '')::text as full_name,
    coalesce(
      (select lr.provider from public.login_records lr where lr.user_id = u.id order by lr.logged_in_at desc limit 1),
      coalesce(u.raw_app_meta_data ->> 'provider', 'email')
    )::text as provider,
    (select lr.provider_id from public.login_records lr where lr.user_id = u.id order by lr.logged_in_at desc limit 1)::text as provider_id,
    (select count(*) from public.login_records lr where lr.user_id = u.id) as login_count,
    coalesce(
      (select max(lr.logged_in_at) from public.login_records lr where lr.user_id = u.id),
      u.last_sign_in_at
    ) as last_login_at
  from auth.users u
  order by coalesce(
    (select max(lr.logged_in_at) from public.login_records lr where lr.user_id = u.id),
    u.last_sign_in_at
  ) desc nulls last
  limit least(coalesce(p_limit, 300), 1000);
end;
$$;

revoke all on function public.admin_list_logins(int) from public, anon;
grant execute on function public.admin_list_logins(int) to authenticated;

-- ============================================================
-- PART 3 — One-time clean-download tokens (same as supabase/paid-download-tokens.sql)
-- ============================================================

create table if not exists public.download_tokens (
  token_hash text primary key,
  request_id uuid not null references public.download_requests(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at timestamptz
);

create index if not exists download_tokens_request_idx on public.download_tokens (request_id);
create index if not exists download_tokens_user_idx on public.download_tokens (user_id, created_at desc);

alter table public.download_tokens enable row level security;
revoke all on public.download_tokens from anon, authenticated;

create or replace function public.complete_download(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  req public.download_requests;
  v_token text;
  v_expires timestamptz := now() + interval '15 minutes';
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  update public.download_requests
     set used_at = now()
   where id = p_id and user_id = v_uid and status = 'approved' and used_at is null
  returning * into req;

  if req.id is null then
    return jsonb_build_object('ok', false, 'error', 'not_approved');
  end if;

  v_token := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');

  insert into public.download_tokens (token_hash, request_id, user_id, expires_at)
  values (encode(pg_catalog.sha256(convert_to(v_token, 'UTF8')), 'hex'), req.id, v_uid, v_expires);

  delete from public.download_tokens where expires_at < now() - interval '1 day';

  return jsonb_build_object('ok', true, 'token', v_token, 'expires_at', v_expires, 'request_id', req.id);
end;
$$;

create or replace function public.redeem_download_token(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  v_hash text;
  v_row public.download_tokens;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  if p_token is null or length(trim(p_token)) < 32 then
    return jsonb_build_object('ok', false, 'error', 'invalid_token');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  v_hash := encode(pg_catalog.sha256(convert_to(lower(trim(p_token)), 'UTF8')), 'hex');

  update public.download_tokens t
     set used_at = now()
   where t.token_hash = v_hash
     and t.user_id = v_uid
     and t.used_at is null
     and t.expires_at > now()
  returning * into v_row;

  if v_row.token_hash is null then
    select * into v_row from public.download_tokens t
     where t.token_hash = v_hash and t.user_id = v_uid
     limit 1;
    if v_row.token_hash is not null then
      return jsonb_build_object('ok', false, 'error',
        case when v_row.used_at is not null then 'token_used' else 'token_expired' end);
    end if;
    return jsonb_build_object('ok', false, 'error', 'invalid_token');
  end if;

  return jsonb_build_object('ok', true, 'request_id', v_row.request_id);
end;
$$;

revoke all on function public.complete_download(uuid) from public, anon;
revoke all on function public.redeem_download_token(text) from public, anon;
grant execute on function public.complete_download(uuid) to authenticated;
grant execute on function public.redeem_download_token(text) to authenticated;

notify pgrst, 'reload schema';


-- ============================================================
-- CV Gallery (same as supabase/cv-gallery.sql)
-- ============================================================

create table if not exists public.cv_gallery (
  id bigserial primary key,
  visitor_id text not null,
  resume_key text not null,
  user_id uuid references auth.users(id) on delete set null,
  full_name text,
  job_title text,
  email text,
  phone text,
  location text,
  resume_name text,
  template_id text,
  template_name text,
  language text not null default 'en',
  photo text,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (visitor_id, resume_key)
);

create index if not exists cv_gallery_user_idx on public.cv_gallery (user_id);
create index if not exists cv_gallery_created_idx on public.cv_gallery (created_at desc);
create index if not exists cv_gallery_template_idx on public.cv_gallery (template_id);
create index if not exists cv_gallery_visitor_idx on public.cv_gallery (visitor_id, updated_at desc);

alter table public.cv_gallery enable row level security;
revoke all on public.cv_gallery from anon, authenticated;
revoke all on sequence public.cv_gallery_id_seq from anon, authenticated;

-- Trim existing galleries: keep at most 5 rows per browser (newest 5 stay).
delete from public.cv_gallery g
using (
  select id, row_number() over (partition by visitor_id order by updated_at desc, id desc) as rn
  from public.cv_gallery
) t
where g.id = t.id and t.rn > 5;

-- Save (or update) one CV in the gallery. Callable by guests (anon) and
-- signed-in users. The same visitor + resume key updates the same row, and
-- each browser keeps at most 5 rows (oldest rows go first).
create or replace function public.save_cv_gallery(
  p_visitor_id text,
  p_resume_key text,
  p_resume_name text default null,
  p_template_id text default null,
  p_template_name text default null,
  p_language text default 'en',
  p_data jsonb default null,
  p_photo text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_visitor text := left(regexp_replace(coalesce(p_visitor_id, ''), '[^a-zA-Z0-9_-]', '', 'g'), 64);
  v_key text := left(coalesce(nullif(trim(p_resume_key), ''), 'draft'), 80);
  v_data jsonb := coalesce(p_data, '{}'::jsonb);
  v_personal jsonb := coalesce(p_data -> 'personal', '{}'::jsonb);
  v_photo text := nullif(trim(coalesce(p_photo, '')), '');
  v_row public.cv_gallery;
begin
  if length(v_visitor) < 8 then
    return jsonb_build_object('ok', false, 'error', 'invalid_visitor');
  end if;

  if jsonb_typeof(v_data) <> 'object' then
    return jsonb_build_object('ok', false, 'error', 'invalid_data');
  end if;

  if octet_length(v_data::text) > 200000 then
    return jsonb_build_object('ok', false, 'error', 'too_large');
  end if;

  if v_photo is not null then
    if length(v_photo) > 600000 or v_photo !~ '^data:image/(png|jpe?g|webp|gif);base64,' then
      v_photo := null;
    end if;
  end if;

  insert into public.cv_gallery (
    visitor_id, resume_key, user_id, full_name, job_title, email, phone, location,
    resume_name, template_id, template_name, language, photo, data
  ) values (
    v_visitor, v_key, auth.uid(),
    left(coalesce(v_personal ->> 'fullName', ''), 120),
    left(coalesce(v_personal ->> 'title', ''), 120),
    left(coalesce(v_personal ->> 'email', ''), 160),
    left(coalesce(v_personal ->> 'phone', ''), 40),
    left(coalesce(v_personal ->> 'location', ''), 160),
    left(coalesce(nullif(trim(p_resume_name), ''), 'Resume'), 120),
    left(coalesce(nullif(trim(p_template_id), ''), ''), 80),
    left(coalesce(nullif(trim(p_template_name), ''), ''), 80),
    case when lower(coalesce(p_language, '')) = 'bn' then 'bn' else 'en' end,
    v_photo,
    v_data
  )
  on conflict (visitor_id, resume_key) do update set
    user_id = coalesce(excluded.user_id, public.cv_gallery.user_id),
    full_name = excluded.full_name,
    job_title = excluded.job_title,
    email = excluded.email,
    phone = excluded.phone,
    location = excluded.location,
    resume_name = excluded.resume_name,
    template_id = excluded.template_id,
    template_name = excluded.template_name,
    language = excluded.language,
    photo = coalesce(excluded.photo, public.cv_gallery.photo),
    data = excluded.data,
    updated_at = now()
  returning * into v_row;

  -- Cap per browser: keep at most 5 CV rows per visitor. The row just saved
  -- is newest (updated_at = now()), so it stays and the oldest rows go first.
  delete from public.cv_gallery g
  where g.visitor_id = v_visitor
    and g.id not in (
      select k.id
      from public.cv_gallery k
      where k.visitor_id = v_visitor
      order by k.updated_at desc, k.id desc
      limit 5
    );

  return jsonb_build_object('ok', true, 'id', v_row.id);
end;
$$;

-- Admin: list of CVs in the gallery (newest first, serial = id).
create or replace function public.admin_list_gallery(p_limit int default 300)
returns table (
  id bigint,
  user_id uuid,
  full_name text,
  job_title text,
  email text,
  phone text,
  location text,
  resume_name text,
  template_id text,
  template_name text,
  language text,
  has_photo boolean,
  is_guest boolean,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    g.id,
    g.user_id,
    coalesce(g.full_name, '')::text as full_name,
    coalesce(g.job_title, '')::text as job_title,
    coalesce(g.email, '')::text as email,
    coalesce(g.phone, '')::text as phone,
    coalesce(g.location, '')::text as location,
    coalesce(g.resume_name, 'Resume')::text as resume_name,
    coalesce(g.template_id, '')::text as template_id,
    coalesce(g.template_name, '')::text as template_name,
    coalesce(g.language, 'en')::text as language,
    (g.photo is not null) as has_photo,
    (g.user_id is null) as is_guest,
    g.created_at,
    g.updated_at
  from public.cv_gallery g
  order by g.id desc
  limit least(coalesce(p_limit, 300), 1000);
end;
$$;

-- Admin: full details of one gallery CV (photo + all sections).
create or replace function public.admin_get_gallery_item(p_id bigint)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth
as $$
declare
  g public.cv_gallery;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select * into g from public.cv_gallery where id = p_id;
  if g.id is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  return jsonb_build_object('ok', true, 'item', jsonb_build_object(
    'id', g.id,
    'user_id', g.user_id,
    'full_name', coalesce(g.full_name, ''),
    'job_title', coalesce(g.job_title, ''),
    'email', coalesce(g.email, ''),
    'phone', coalesce(g.phone, ''),
    'location', coalesce(g.location, ''),
    'resume_name', coalesce(g.resume_name, ''),
    'template_id', coalesce(g.template_id, ''),
    'template_name', coalesce(g.template_name, ''),
    'language', coalesce(g.language, 'en'),
    'photo', g.photo,
    'data', g.data,
    'created_at', g.created_at,
    'updated_at', g.updated_at
  ));
end;
$$;

-- Save is open to everyone (guests too); listing/details are admin-only.
revoke all on function public.save_cv_gallery(text, text, text, text, text, text, jsonb, text) from public;
grant execute on function public.save_cv_gallery(text, text, text, text, text, text, jsonb, text) to anon, authenticated;

revoke all on function public.admin_list_gallery(int) from public, anon;
revoke all on function public.admin_get_gallery_item(bigint) from public, anon;
grant execute on function public.admin_list_gallery(int) to authenticated;
grant execute on function public.admin_get_gallery_item(bigint) to authenticated;

notify pgrst, 'reload schema';

-- ============================================================
-- Template prices for the 1,000 new templates (500 English + 500 Bangla)
-- (same rows as the second half of supabase/template-prices-1200.sql)
-- ============================================================

insert into public.template_prices (template_id, price, archetype, base_font, category) values
  ('en-aurel-pro', 37, 'sidebar-left', 'sourcesans', 'modern'),
  ('en-bold-pro', 33, 'banner-bd', 'cormorant', 'professional'),
  ('en-civic-pro', 19, 'bd-table', 'dmsans', 'minimal'),
  ('en-dawn-pro', 47, 'minimal-teal', 'playfair', 'creative'),
  ('en-elite-pro', 57, 'sidebar-bars', 'inter', 'executive'),
  ('en-grand-pro', 20, 'ats-table', 'plusjakarta', 'student'),
  ('en-halo-pro', 42, 'timeline', 'librebaskerville', 'academic'),
  ('en-ivy-pro', 12, 'europass', 'spacegrotesk', 'ats'),
  ('en-jade-pro', 37, 'sidebar-right', 'merriweather', 'modern'),
  ('en-keen-pro', 35, 'banner-split', 'poppins', 'professional'),
  ('en-lumen-pro', 16, 'ats-pure', 'outfit', 'minimal'),
  ('en-mint-pro', 48, 'classic-boxed', 'robotoslab', 'creative'),
  ('en-noble-pro', 58, 'sidebar-dark', 'ibmplex', 'executive'),
  ('en-onyx-pro', 24, 'sidebar-left', 'lora', 'student'),
  ('en-prime-pro', 44, 'banner-bd', 'montserrat', 'academic'),
  ('en-quill-pro', 13, 'bd-table', 'manrope', 'ats'),
  ('en-rise-pro', 35, 'minimal-teal', 'jetbrains', 'modern'),
  ('en-swift-pro', 32, 'sidebar-bars', 'sourcesans', 'professional'),
  ('en-trust-pro', 16, 'ats-table', 'cormorant', 'minimal'),
  ('en-urban-pro', 49, 'timeline', 'dmsans', 'creative'),
  ('en-vista-pro', 54, 'europass', 'playfair', 'executive'),
  ('en-wave-pro', 24, 'sidebar-right', 'inter', 'student'),
  ('en-zen-pro', 46, 'banner-split', 'plusjakarta', 'academic'),
  ('en-apex-pro', 10, 'ats-pure', 'librebaskerville', 'ats'),
  ('en-focus-pro', 36, 'classic-boxed', 'spacegrotesk', 'modern'),
  ('en-aurel-edge', 33, 'sidebar-dark', 'merriweather', 'professional'),
  ('en-bold-edge', 20, 'sidebar-left', 'poppins', 'minimal'),
  ('en-civic-edge', 51, 'banner-bd', 'outfit', 'creative'),
  ('en-dawn-edge', 55, 'bd-table', 'robotoslab', 'executive'),
  ('en-elite-edge', 22, 'minimal-teal', 'ibmplex', 'student'),
  ('en-grand-edge', 43, 'sidebar-bars', 'lora', 'academic'),
  ('en-halo-edge', 10, 'ats-table', 'montserrat', 'ats'),
  ('en-ivy-edge', 37, 'timeline', 'manrope', 'modern'),
  ('en-jade-edge', 29, 'europass', 'jetbrains', 'professional'),
  ('en-keen-edge', 20, 'sidebar-right', 'sourcesans', 'minimal'),
  ('en-lumen-edge', 53, 'banner-split', 'cormorant', 'creative'),
  ('en-mint-edge', 52, 'ats-pure', 'dmsans', 'executive'),
  ('en-noble-edge', 23, 'classic-boxed', 'playfair', 'student'),
  ('en-onyx-edge', 44, 'sidebar-dark', 'inter', 'academic'),
  ('en-prime-edge', 14, 'sidebar-left', 'plusjakarta', 'ats'),
  ('en-quill-edge', 39, 'banner-bd', 'librebaskerville', 'modern'),
  ('en-rise-edge', 30, 'bd-table', 'spacegrotesk', 'professional'),
  ('en-swift-edge', 18, 'minimal-teal', 'merriweather', 'minimal'),
  ('en-trust-edge', 50, 'sidebar-bars', 'poppins', 'creative'),
  ('en-urban-edge', 52, 'ats-table', 'outfit', 'executive'),
  ('en-vista-edge', 24, 'timeline', 'robotoslab', 'student'),
  ('en-wave-edge', 40, 'europass', 'ibmplex', 'academic'),
  ('en-zen-edge', 14, 'sidebar-right', 'lora', 'ats'),
  ('en-apex-edge', 41, 'banner-split', 'montserrat', 'modern'),
  ('en-focus-edge', 27, 'ats-pure', 'manrope', 'professional'),
  ('en-aurel-line', 19, 'classic-boxed', 'jetbrains', 'minimal'),
  ('en-bold-line', 51, 'sidebar-dark', 'sourcesans', 'creative'),
  ('en-civic-line', 56, 'sidebar-left', 'cormorant', 'executive'),
  ('en-dawn-line', 26, 'banner-bd', 'dmsans', 'student'),
  ('en-elite-line', 41, 'bd-table', 'playfair', 'academic'),
  ('en-grand-line', 12, 'minimal-teal', 'inter', 'ats'),
  ('en-halo-line', 38, 'sidebar-bars', 'plusjakarta', 'modern'),
  ('en-ivy-line', 27, 'ats-table', 'librebaskerville', 'professional'),
  ('en-jade-line', 20, 'timeline', 'spacegrotesk', 'minimal'),
  ('en-keen-line', 47, 'europass', 'merriweather', 'creative'),
  ('en-lumen-line', 56, 'sidebar-right', 'poppins', 'executive'),
  ('en-mint-line', 28, 'banner-split', 'outfit', 'student'),
  ('en-noble-line', 38, 'ats-pure', 'robotoslab', 'academic'),
  ('en-onyx-line', 13, 'classic-boxed', 'ibmplex', 'ats'),
  ('en-prime-line', 39, 'sidebar-dark', 'lora', 'modern'),
  ('en-quill-line', 31, 'sidebar-left', 'montserrat', 'professional'),
  ('en-rise-line', 22, 'banner-bd', 'manrope', 'minimal'),
  ('en-swift-line', 48, 'bd-table', 'jetbrains', 'creative'),
  ('en-trust-line', 54, 'minimal-teal', 'sourcesans', 'executive'),
  ('en-urban-line', 25, 'sidebar-bars', 'cormorant', 'student'),
  ('en-vista-line', 38, 'ats-table', 'dmsans', 'academic'),
  ('en-wave-line', 14, 'timeline', 'playfair', 'ats'),
  ('en-zen-line', 35, 'europass', 'inter', 'modern'),
  ('en-apex-line', 31, 'sidebar-right', 'plusjakarta', 'professional'),
  ('en-focus-line', 24, 'banner-split', 'librebaskerville', 'minimal'),
  ('en-aurel-craft', 45, 'ats-pure', 'spacegrotesk', 'creative'),
  ('en-bold-craft', 55, 'classic-boxed', 'merriweather', 'executive'),
  ('en-civic-craft', 26, 'sidebar-dark', 'poppins', 'student'),
  ('en-dawn-craft', 42, 'sidebar-left', 'outfit', 'academic'),
  ('en-elite-craft', 16, 'banner-bd', 'robotoslab', 'ats'),
  ('en-grand-craft', 36, 'bd-table', 'ibmplex', 'modern'),
  ('en-halo-craft', 29, 'minimal-teal', 'lora', 'professional'),
  ('en-ivy-craft', 21, 'sidebar-bars', 'montserrat', 'minimal'),
  ('en-jade-craft', 45, 'ats-table', 'manrope', 'creative'),
  ('en-keen-craft', 56, 'timeline', 'jetbrains', 'executive'),
  ('en-lumen-craft', 22, 'europass', 'sourcesans', 'student'),
  ('en-mint-craft', 42, 'sidebar-right', 'cormorant', 'academic'),
  ('en-noble-craft', 18, 'banner-split', 'dmsans', 'ats'),
  ('en-onyx-craft', 33, 'ats-pure', 'playfair', 'modern'),
  ('en-prime-craft', 30, 'classic-boxed', 'inter', 'professional'),
  ('en-quill-craft', 22, 'sidebar-dark', 'plusjakarta', 'minimal'),
  ('en-rise-craft', 49, 'sidebar-left', 'librebaskerville', 'creative'),
  ('en-swift-craft', 58, 'banner-bd', 'spacegrotesk', 'executive'),
  ('en-trust-craft', 23, 'bd-table', 'merriweather', 'student'),
  ('en-urban-craft', 40, 'minimal-teal', 'poppins', 'academic'),
  ('en-vista-craft', 15, 'sidebar-bars', 'outfit', 'ats'),
  ('en-wave-craft', 33, 'ats-table', 'robotoslab', 'modern'),
  ('en-zen-craft', 31, 'timeline', 'ibmplex', 'professional'),
  ('en-apex-craft', 18, 'europass', 'lora', 'minimal'),
  ('en-focus-craft', 49, 'sidebar-right', 'montserrat', 'creative'),
  ('en-aurel-frame', 60, 'banner-split', 'manrope', 'executive'),
  ('en-bold-frame', 20, 'ats-pure', 'jetbrains', 'student'),
  ('en-civic-frame', 41, 'classic-boxed', 'sourcesans', 'academic'),
  ('en-dawn-frame', 16, 'sidebar-dark', 'cormorant', 'ats'),
  ('en-elite-frame', 37, 'sidebar-left', 'dmsans', 'modern'),
  ('en-grand-frame', 33, 'banner-bd', 'playfair', 'professional'),
  ('en-halo-frame', 19, 'bd-table', 'inter', 'minimal'),
  ('en-ivy-frame', 47, 'minimal-teal', 'plusjakarta', 'creative'),
  ('en-jade-frame', 57, 'sidebar-bars', 'librebaskerville', 'executive'),
  ('en-keen-frame', 20, 'ats-table', 'spacegrotesk', 'student'),
  ('en-lumen-frame', 42, 'timeline', 'merriweather', 'academic'),
  ('en-mint-frame', 12, 'europass', 'poppins', 'ats'),
  ('en-noble-frame', 37, 'sidebar-right', 'outfit', 'modern'),
  ('en-onyx-frame', 35, 'banner-split', 'robotoslab', 'professional'),
  ('en-prime-frame', 16, 'ats-pure', 'ibmplex', 'minimal'),
  ('en-quill-frame', 48, 'classic-boxed', 'lora', 'creative'),
  ('en-rise-frame', 58, 'sidebar-dark', 'montserrat', 'executive'),
  ('en-swift-frame', 24, 'sidebar-left', 'manrope', 'student'),
  ('en-trust-frame', 44, 'banner-bd', 'jetbrains', 'academic'),
  ('en-urban-frame', 13, 'bd-table', 'sourcesans', 'ats'),
  ('en-vista-frame', 35, 'minimal-teal', 'cormorant', 'modern'),
  ('en-wave-frame', 32, 'sidebar-bars', 'dmsans', 'professional'),
  ('en-zen-frame', 16, 'ats-table', 'playfair', 'minimal'),
  ('en-apex-frame', 49, 'timeline', 'inter', 'creative'),
  ('en-focus-frame', 54, 'europass', 'plusjakarta', 'executive'),
  ('en-aurel-grid', 24, 'sidebar-right', 'librebaskerville', 'student'),
  ('en-bold-grid', 46, 'banner-split', 'spacegrotesk', 'academic'),
  ('en-civic-grid', 10, 'ats-pure', 'merriweather', 'ats'),
  ('en-dawn-grid', 36, 'classic-boxed', 'poppins', 'modern'),
  ('en-elite-grid', 33, 'sidebar-dark', 'outfit', 'professional'),
  ('en-grand-grid', 20, 'sidebar-left', 'robotoslab', 'minimal'),
  ('en-halo-grid', 51, 'banner-bd', 'ibmplex', 'creative'),
  ('en-ivy-grid', 55, 'bd-table', 'lora', 'executive'),
  ('en-jade-grid', 22, 'minimal-teal', 'montserrat', 'student'),
  ('en-keen-grid', 43, 'sidebar-bars', 'manrope', 'academic'),
  ('en-lumen-grid', 10, 'ats-table', 'jetbrains', 'ats'),
  ('en-mint-grid', 37, 'timeline', 'sourcesans', 'modern'),
  ('en-noble-grid', 29, 'europass', 'cormorant', 'professional'),
  ('en-onyx-grid', 20, 'sidebar-right', 'dmsans', 'minimal'),
  ('en-prime-grid', 53, 'banner-split', 'playfair', 'creative'),
  ('en-quill-grid', 52, 'ats-pure', 'inter', 'executive'),
  ('en-rise-grid', 23, 'classic-boxed', 'plusjakarta', 'student'),
  ('en-swift-grid', 44, 'sidebar-dark', 'librebaskerville', 'academic'),
  ('en-trust-grid', 14, 'sidebar-left', 'spacegrotesk', 'ats'),
  ('en-urban-grid', 39, 'banner-bd', 'merriweather', 'modern'),
  ('en-vista-grid', 30, 'bd-table', 'poppins', 'professional'),
  ('en-wave-grid', 18, 'minimal-teal', 'outfit', 'minimal'),
  ('en-zen-grid', 50, 'sidebar-bars', 'robotoslab', 'creative'),
  ('en-apex-grid', 52, 'ats-table', 'ibmplex', 'executive'),
  ('en-focus-grid', 24, 'timeline', 'lora', 'student'),
  ('en-aurel-path', 40, 'europass', 'montserrat', 'academic'),
  ('en-bold-path', 14, 'sidebar-right', 'manrope', 'ats'),
  ('en-civic-path', 41, 'banner-split', 'jetbrains', 'modern'),
  ('en-dawn-path', 27, 'ats-pure', 'sourcesans', 'professional'),
  ('en-elite-path', 19, 'classic-boxed', 'cormorant', 'minimal'),
  ('en-grand-path', 51, 'sidebar-dark', 'dmsans', 'creative'),
  ('en-halo-path', 56, 'sidebar-left', 'playfair', 'executive'),
  ('en-ivy-path', 26, 'banner-bd', 'inter', 'student'),
  ('en-jade-path', 41, 'bd-table', 'plusjakarta', 'academic'),
  ('en-keen-path', 12, 'minimal-teal', 'librebaskerville', 'ats'),
  ('en-lumen-path', 38, 'sidebar-bars', 'spacegrotesk', 'modern'),
  ('en-mint-path', 27, 'ats-table', 'merriweather', 'professional'),
  ('en-noble-path', 20, 'timeline', 'poppins', 'minimal'),
  ('en-onyx-path', 47, 'europass', 'outfit', 'creative'),
  ('en-prime-path', 56, 'sidebar-right', 'robotoslab', 'executive'),
  ('en-quill-path', 28, 'banner-split', 'ibmplex', 'student'),
  ('en-rise-path', 38, 'ats-pure', 'lora', 'academic'),
  ('en-swift-path', 13, 'classic-boxed', 'montserrat', 'ats'),
  ('en-trust-path', 39, 'sidebar-dark', 'manrope', 'modern'),
  ('en-urban-path', 31, 'sidebar-left', 'jetbrains', 'professional'),
  ('en-vista-path', 22, 'banner-bd', 'sourcesans', 'minimal'),
  ('en-wave-path', 48, 'bd-table', 'cormorant', 'creative'),
  ('en-zen-path', 54, 'minimal-teal', 'dmsans', 'executive'),
  ('en-apex-path', 25, 'sidebar-bars', 'playfair', 'student'),
  ('en-focus-path', 38, 'ats-table', 'inter', 'academic'),
  ('en-aurel-point', 14, 'timeline', 'plusjakarta', 'ats'),
  ('en-bold-point', 35, 'europass', 'librebaskerville', 'modern'),
  ('en-civic-point', 31, 'sidebar-right', 'spacegrotesk', 'professional'),
  ('en-dawn-point', 24, 'banner-split', 'merriweather', 'minimal'),
  ('en-elite-point', 45, 'ats-pure', 'poppins', 'creative'),
  ('en-grand-point', 55, 'classic-boxed', 'outfit', 'executive'),
  ('en-halo-point', 26, 'sidebar-dark', 'robotoslab', 'student'),
  ('en-ivy-point', 42, 'sidebar-left', 'ibmplex', 'academic'),
  ('en-jade-point', 16, 'banner-bd', 'lora', 'ats'),
  ('en-keen-point', 36, 'bd-table', 'montserrat', 'modern'),
  ('en-lumen-point', 29, 'minimal-teal', 'manrope', 'professional'),
  ('en-mint-point', 21, 'sidebar-bars', 'jetbrains', 'minimal'),
  ('en-noble-point', 45, 'ats-table', 'sourcesans', 'creative'),
  ('en-onyx-point', 56, 'timeline', 'cormorant', 'executive'),
  ('en-prime-point', 22, 'europass', 'dmsans', 'student'),
  ('en-quill-point', 42, 'sidebar-right', 'playfair', 'academic'),
  ('en-rise-point', 18, 'banner-split', 'inter', 'ats'),
  ('en-swift-point', 33, 'ats-pure', 'plusjakarta', 'modern'),
  ('en-trust-point', 30, 'classic-boxed', 'librebaskerville', 'professional'),
  ('en-urban-point', 22, 'sidebar-dark', 'spacegrotesk', 'minimal'),
  ('en-vista-point', 49, 'sidebar-left', 'merriweather', 'creative'),
  ('en-wave-point', 58, 'banner-bd', 'poppins', 'executive'),
  ('en-zen-point', 23, 'bd-table', 'outfit', 'student'),
  ('en-apex-point', 40, 'minimal-teal', 'robotoslab', 'academic'),
  ('en-focus-point', 15, 'sidebar-bars', 'ibmplex', 'ats'),
  ('en-aurel-works', 33, 'ats-table', 'lora', 'modern'),
  ('en-bold-works', 31, 'timeline', 'montserrat', 'professional'),
  ('en-civic-works', 18, 'europass', 'manrope', 'minimal'),
  ('en-dawn-works', 49, 'sidebar-right', 'jetbrains', 'creative'),
  ('en-elite-works', 60, 'banner-split', 'sourcesans', 'executive'),
  ('en-grand-works', 20, 'ats-pure', 'cormorant', 'student'),
  ('en-halo-works', 41, 'classic-boxed', 'dmsans', 'academic'),
  ('en-ivy-works', 16, 'sidebar-dark', 'playfair', 'ats'),
  ('en-jade-works', 37, 'sidebar-left', 'inter', 'modern'),
  ('en-keen-works', 33, 'banner-bd', 'plusjakarta', 'professional'),
  ('en-lumen-works', 19, 'bd-table', 'librebaskerville', 'minimal'),
  ('en-mint-works', 47, 'minimal-teal', 'spacegrotesk', 'creative'),
  ('en-noble-works', 57, 'sidebar-bars', 'merriweather', 'executive'),
  ('en-onyx-works', 20, 'ats-table', 'poppins', 'student'),
  ('en-prime-works', 42, 'timeline', 'outfit', 'academic'),
  ('en-quill-works', 12, 'europass', 'robotoslab', 'ats'),
  ('en-rise-works', 37, 'sidebar-right', 'ibmplex', 'modern'),
  ('en-swift-works', 35, 'banner-split', 'lora', 'professional'),
  ('en-trust-works', 16, 'ats-pure', 'montserrat', 'minimal'),
  ('en-urban-works', 48, 'classic-boxed', 'manrope', 'creative'),
  ('en-vista-works', 58, 'sidebar-dark', 'jetbrains', 'executive'),
  ('en-wave-works', 24, 'sidebar-left', 'sourcesans', 'student'),
  ('en-zen-works', 44, 'banner-bd', 'cormorant', 'academic'),
  ('en-apex-works', 13, 'bd-table', 'dmsans', 'ats'),
  ('en-focus-works', 35, 'minimal-teal', 'playfair', 'modern'),
  ('en-aurel-lab', 32, 'sidebar-bars', 'inter', 'professional'),
  ('en-bold-lab', 16, 'ats-table', 'plusjakarta', 'minimal'),
  ('en-civic-lab', 49, 'timeline', 'librebaskerville', 'creative'),
  ('en-dawn-lab', 54, 'europass', 'spacegrotesk', 'executive'),
  ('en-elite-lab', 24, 'sidebar-right', 'merriweather', 'student'),
  ('en-grand-lab', 46, 'banner-split', 'poppins', 'academic'),
  ('en-halo-lab', 10, 'ats-pure', 'outfit', 'ats'),
  ('en-ivy-lab', 36, 'classic-boxed', 'robotoslab', 'modern'),
  ('en-jade-lab', 33, 'sidebar-dark', 'ibmplex', 'professional'),
  ('en-keen-lab', 20, 'sidebar-left', 'lora', 'minimal'),
  ('en-lumen-lab', 51, 'banner-bd', 'montserrat', 'creative'),
  ('en-mint-lab', 55, 'bd-table', 'manrope', 'executive'),
  ('en-noble-lab', 22, 'minimal-teal', 'jetbrains', 'student'),
  ('en-onyx-lab', 43, 'sidebar-bars', 'sourcesans', 'academic'),
  ('en-prime-lab', 10, 'ats-table', 'cormorant', 'ats'),
  ('en-quill-lab', 37, 'timeline', 'dmsans', 'modern'),
  ('en-rise-lab', 29, 'europass', 'playfair', 'professional'),
  ('en-swift-lab', 20, 'sidebar-right', 'inter', 'minimal'),
  ('en-trust-lab', 53, 'banner-split', 'plusjakarta', 'creative'),
  ('en-urban-lab', 52, 'ats-pure', 'librebaskerville', 'executive'),
  ('en-vista-lab', 23, 'classic-boxed', 'spacegrotesk', 'student'),
  ('en-wave-lab', 44, 'sidebar-dark', 'merriweather', 'academic'),
  ('en-zen-lab', 14, 'sidebar-left', 'poppins', 'ats'),
  ('en-apex-lab', 39, 'banner-bd', 'outfit', 'modern'),
  ('en-focus-lab', 30, 'bd-table', 'robotoslab', 'professional'),
  ('en-aurel-space', 18, 'minimal-teal', 'ibmplex', 'minimal'),
  ('en-bold-space', 50, 'sidebar-bars', 'lora', 'creative'),
  ('en-civic-space', 52, 'ats-table', 'montserrat', 'executive'),
  ('en-dawn-space', 24, 'timeline', 'manrope', 'student'),
  ('en-elite-space', 40, 'europass', 'jetbrains', 'academic'),
  ('en-grand-space', 14, 'sidebar-right', 'sourcesans', 'ats'),
  ('en-halo-space', 41, 'banner-split', 'cormorant', 'modern'),
  ('en-ivy-space', 27, 'ats-pure', 'dmsans', 'professional'),
  ('en-jade-space', 19, 'classic-boxed', 'playfair', 'minimal'),
  ('en-keen-space', 51, 'sidebar-dark', 'inter', 'creative'),
  ('en-lumen-space', 56, 'sidebar-left', 'plusjakarta', 'executive'),
  ('en-mint-space', 26, 'banner-bd', 'librebaskerville', 'student'),
  ('en-noble-space', 41, 'bd-table', 'spacegrotesk', 'academic'),
  ('en-onyx-space', 12, 'minimal-teal', 'merriweather', 'ats'),
  ('en-prime-space', 38, 'sidebar-bars', 'poppins', 'modern'),
  ('en-quill-space', 27, 'ats-table', 'outfit', 'professional'),
  ('en-rise-space', 20, 'timeline', 'robotoslab', 'minimal'),
  ('en-swift-space', 47, 'europass', 'ibmplex', 'creative'),
  ('en-trust-space', 56, 'sidebar-right', 'lora', 'executive'),
  ('en-urban-space', 28, 'banner-split', 'montserrat', 'student'),
  ('en-vista-space', 38, 'ats-pure', 'manrope', 'academic'),
  ('en-wave-space', 13, 'classic-boxed', 'jetbrains', 'ats'),
  ('en-zen-space', 39, 'sidebar-dark', 'sourcesans', 'modern'),
  ('en-apex-space', 31, 'sidebar-left', 'cormorant', 'professional'),
  ('en-focus-space', 22, 'banner-bd', 'dmsans', 'minimal'),
  ('en-aurel-view', 48, 'bd-table', 'playfair', 'creative'),
  ('en-bold-view', 54, 'minimal-teal', 'inter', 'executive'),
  ('en-civic-view', 25, 'sidebar-bars', 'plusjakarta', 'student'),
  ('en-dawn-view', 38, 'ats-table', 'librebaskerville', 'academic'),
  ('en-elite-view', 14, 'timeline', 'spacegrotesk', 'ats'),
  ('en-grand-view', 35, 'europass', 'merriweather', 'modern'),
  ('en-halo-view', 31, 'sidebar-right', 'poppins', 'professional'),
  ('en-ivy-view', 24, 'banner-split', 'outfit', 'minimal'),
  ('en-jade-view', 45, 'ats-pure', 'robotoslab', 'creative'),
  ('en-keen-view', 55, 'classic-boxed', 'ibmplex', 'executive'),
  ('en-lumen-view', 26, 'sidebar-dark', 'lora', 'student'),
  ('en-mint-view', 42, 'sidebar-left', 'montserrat', 'academic'),
  ('en-noble-view', 16, 'banner-bd', 'manrope', 'ats'),
  ('en-onyx-view', 36, 'bd-table', 'jetbrains', 'modern'),
  ('en-prime-view', 29, 'minimal-teal', 'sourcesans', 'professional'),
  ('en-quill-view', 21, 'sidebar-bars', 'cormorant', 'minimal'),
  ('en-rise-view', 45, 'ats-table', 'dmsans', 'creative'),
  ('en-swift-view', 56, 'timeline', 'playfair', 'executive'),
  ('en-trust-view', 22, 'europass', 'inter', 'student'),
  ('en-urban-view', 42, 'sidebar-right', 'plusjakarta', 'academic'),
  ('en-vista-view', 18, 'banner-split', 'librebaskerville', 'ats'),
  ('en-wave-view', 33, 'ats-pure', 'spacegrotesk', 'modern'),
  ('en-zen-view', 30, 'classic-boxed', 'merriweather', 'professional'),
  ('en-apex-view', 22, 'sidebar-dark', 'poppins', 'minimal'),
  ('en-focus-view', 49, 'sidebar-left', 'outfit', 'creative'),
  ('en-aurel-star', 58, 'banner-bd', 'robotoslab', 'executive'),
  ('en-bold-star', 23, 'bd-table', 'ibmplex', 'student'),
  ('en-civic-star', 40, 'minimal-teal', 'lora', 'academic'),
  ('en-dawn-star', 15, 'sidebar-bars', 'montserrat', 'ats'),
  ('en-elite-star', 33, 'ats-table', 'manrope', 'modern'),
  ('en-grand-star', 31, 'timeline', 'jetbrains', 'professional'),
  ('en-halo-star', 18, 'europass', 'sourcesans', 'minimal'),
  ('en-ivy-star', 49, 'sidebar-right', 'cormorant', 'creative'),
  ('en-jade-star', 60, 'banner-split', 'dmsans', 'executive'),
  ('en-keen-star', 20, 'ats-pure', 'playfair', 'student'),
  ('en-lumen-star', 41, 'classic-boxed', 'inter', 'academic'),
  ('en-mint-star', 16, 'sidebar-dark', 'plusjakarta', 'ats'),
  ('en-noble-star', 37, 'sidebar-left', 'librebaskerville', 'modern'),
  ('en-onyx-star', 33, 'banner-bd', 'spacegrotesk', 'professional'),
  ('en-prime-star', 19, 'bd-table', 'merriweather', 'minimal'),
  ('en-quill-star', 47, 'minimal-teal', 'poppins', 'creative'),
  ('en-rise-star', 57, 'sidebar-bars', 'outfit', 'executive'),
  ('en-swift-star', 20, 'ats-table', 'robotoslab', 'student'),
  ('en-trust-star', 42, 'timeline', 'ibmplex', 'academic'),
  ('en-urban-star', 12, 'europass', 'lora', 'ats'),
  ('en-vista-star', 37, 'sidebar-right', 'montserrat', 'modern'),
  ('en-wave-star', 35, 'banner-split', 'manrope', 'professional'),
  ('en-zen-star', 16, 'ats-pure', 'jetbrains', 'minimal'),
  ('en-apex-star', 48, 'classic-boxed', 'sourcesans', 'creative'),
  ('en-focus-star', 58, 'sidebar-dark', 'cormorant', 'executive'),
  ('en-aurel-core', 24, 'sidebar-left', 'dmsans', 'student'),
  ('en-bold-core', 44, 'banner-bd', 'playfair', 'academic'),
  ('en-civic-core', 13, 'bd-table', 'inter', 'ats'),
  ('en-dawn-core', 35, 'minimal-teal', 'plusjakarta', 'modern'),
  ('en-elite-core', 32, 'sidebar-bars', 'librebaskerville', 'professional'),
  ('en-grand-core', 16, 'ats-table', 'spacegrotesk', 'minimal'),
  ('en-halo-core', 49, 'timeline', 'merriweather', 'creative'),
  ('en-ivy-core', 54, 'europass', 'poppins', 'executive'),
  ('en-jade-core', 24, 'sidebar-right', 'outfit', 'student'),
  ('en-keen-core', 46, 'banner-split', 'robotoslab', 'academic'),
  ('en-lumen-core', 10, 'ats-pure', 'ibmplex', 'ats'),
  ('en-mint-core', 36, 'classic-boxed', 'lora', 'modern'),
  ('en-noble-core', 33, 'sidebar-dark', 'montserrat', 'professional'),
  ('en-onyx-core', 20, 'sidebar-left', 'manrope', 'minimal'),
  ('en-prime-core', 51, 'banner-bd', 'jetbrains', 'creative'),
  ('en-quill-core', 55, 'bd-table', 'sourcesans', 'executive'),
  ('en-rise-core', 22, 'minimal-teal', 'cormorant', 'student'),
  ('en-swift-core', 43, 'sidebar-bars', 'dmsans', 'academic'),
  ('en-trust-core', 10, 'ats-table', 'playfair', 'ats'),
  ('en-urban-core', 37, 'timeline', 'inter', 'modern'),
  ('en-vista-core', 29, 'europass', 'plusjakarta', 'professional'),
  ('en-wave-core', 20, 'sidebar-right', 'librebaskerville', 'minimal'),
  ('en-zen-core', 53, 'banner-split', 'spacegrotesk', 'creative'),
  ('en-apex-core', 52, 'ats-pure', 'merriweather', 'executive'),
  ('en-focus-core', 23, 'classic-boxed', 'poppins', 'student'),
  ('en-aurel-flow', 44, 'sidebar-dark', 'outfit', 'academic'),
  ('en-bold-flow', 14, 'sidebar-left', 'robotoslab', 'ats'),
  ('en-civic-flow', 39, 'banner-bd', 'ibmplex', 'modern'),
  ('en-dawn-flow', 30, 'bd-table', 'lora', 'professional'),
  ('en-elite-flow', 18, 'minimal-teal', 'montserrat', 'minimal'),
  ('en-grand-flow', 50, 'sidebar-bars', 'manrope', 'creative'),
  ('en-halo-flow', 52, 'ats-table', 'jetbrains', 'executive'),
  ('en-ivy-flow', 24, 'timeline', 'sourcesans', 'student'),
  ('en-jade-flow', 40, 'europass', 'cormorant', 'academic'),
  ('en-keen-flow', 14, 'sidebar-right', 'dmsans', 'ats'),
  ('en-lumen-flow', 41, 'banner-split', 'playfair', 'modern'),
  ('en-mint-flow', 27, 'ats-pure', 'inter', 'professional'),
  ('en-noble-flow', 19, 'classic-boxed', 'plusjakarta', 'minimal'),
  ('en-onyx-flow', 51, 'sidebar-dark', 'librebaskerville', 'creative'),
  ('en-prime-flow', 56, 'sidebar-left', 'spacegrotesk', 'executive'),
  ('en-quill-flow', 26, 'banner-bd', 'merriweather', 'student'),
  ('en-rise-flow', 41, 'bd-table', 'poppins', 'academic'),
  ('en-swift-flow', 12, 'minimal-teal', 'outfit', 'ats'),
  ('en-trust-flow', 38, 'sidebar-bars', 'robotoslab', 'modern'),
  ('en-urban-flow', 27, 'ats-table', 'ibmplex', 'professional'),
  ('en-vista-flow', 20, 'timeline', 'lora', 'minimal'),
  ('en-wave-flow', 47, 'europass', 'montserrat', 'creative'),
  ('en-zen-flow', 56, 'sidebar-right', 'manrope', 'executive'),
  ('en-apex-flow', 28, 'banner-split', 'jetbrains', 'student'),
  ('en-focus-flow', 38, 'ats-pure', 'sourcesans', 'academic'),
  ('en-aurel-form', 13, 'classic-boxed', 'cormorant', 'ats'),
  ('en-bold-form', 39, 'sidebar-dark', 'dmsans', 'modern'),
  ('en-civic-form', 31, 'sidebar-left', 'playfair', 'professional'),
  ('en-dawn-form', 22, 'banner-bd', 'inter', 'minimal'),
  ('en-elite-form', 48, 'bd-table', 'plusjakarta', 'creative'),
  ('en-grand-form', 54, 'minimal-teal', 'librebaskerville', 'executive'),
  ('en-halo-form', 25, 'sidebar-bars', 'spacegrotesk', 'student'),
  ('en-ivy-form', 38, 'ats-table', 'merriweather', 'academic'),
  ('en-jade-form', 14, 'timeline', 'poppins', 'ats'),
  ('en-keen-form', 35, 'europass', 'outfit', 'modern'),
  ('en-lumen-form', 31, 'sidebar-right', 'robotoslab', 'professional'),
  ('en-mint-form', 24, 'banner-split', 'ibmplex', 'minimal'),
  ('en-noble-form', 45, 'ats-pure', 'lora', 'creative'),
  ('en-onyx-form', 55, 'classic-boxed', 'montserrat', 'executive'),
  ('en-prime-form', 26, 'sidebar-dark', 'manrope', 'student'),
  ('en-quill-form', 42, 'sidebar-left', 'jetbrains', 'academic'),
  ('en-rise-form', 16, 'banner-bd', 'sourcesans', 'ats'),
  ('en-swift-form', 36, 'bd-table', 'cormorant', 'modern'),
  ('en-trust-form', 29, 'minimal-teal', 'dmsans', 'professional'),
  ('en-urban-form', 21, 'sidebar-bars', 'playfair', 'minimal'),
  ('en-vista-form', 45, 'ats-table', 'inter', 'creative'),
  ('en-wave-form', 56, 'timeline', 'plusjakarta', 'executive'),
  ('en-zen-form', 22, 'europass', 'librebaskerville', 'student'),
  ('en-apex-form', 42, 'sidebar-right', 'spacegrotesk', 'academic'),
  ('en-focus-form', 18, 'banner-split', 'merriweather', 'ats'),
  ('en-aurel-shift', 33, 'ats-pure', 'poppins', 'modern'),
  ('en-bold-shift', 30, 'classic-boxed', 'outfit', 'professional'),
  ('en-civic-shift', 22, 'sidebar-dark', 'robotoslab', 'minimal'),
  ('en-dawn-shift', 49, 'sidebar-left', 'ibmplex', 'creative'),
  ('en-elite-shift', 58, 'banner-bd', 'lora', 'executive'),
  ('en-grand-shift', 23, 'bd-table', 'montserrat', 'student'),
  ('en-halo-shift', 40, 'minimal-teal', 'manrope', 'academic'),
  ('en-ivy-shift', 15, 'sidebar-bars', 'jetbrains', 'ats'),
  ('en-jade-shift', 33, 'ats-table', 'sourcesans', 'modern'),
  ('en-keen-shift', 31, 'timeline', 'cormorant', 'professional'),
  ('en-lumen-shift', 18, 'europass', 'dmsans', 'minimal'),
  ('en-mint-shift', 49, 'sidebar-right', 'playfair', 'creative'),
  ('en-noble-shift', 60, 'banner-split', 'inter', 'executive'),
  ('en-onyx-shift', 20, 'ats-pure', 'plusjakarta', 'student'),
  ('en-prime-shift', 41, 'classic-boxed', 'librebaskerville', 'academic'),
  ('en-quill-shift', 16, 'sidebar-dark', 'spacegrotesk', 'ats'),
  ('en-rise-shift', 37, 'sidebar-left', 'merriweather', 'modern'),
  ('en-swift-shift', 33, 'banner-bd', 'poppins', 'professional'),
  ('en-trust-shift', 19, 'bd-table', 'outfit', 'minimal'),
  ('en-urban-shift', 47, 'minimal-teal', 'robotoslab', 'creative'),
  ('en-vista-shift', 57, 'sidebar-bars', 'ibmplex', 'executive'),
  ('en-wave-shift', 20, 'ats-table', 'lora', 'student'),
  ('en-zen-shift', 42, 'timeline', 'montserrat', 'academic'),
  ('en-apex-shift', 12, 'europass', 'manrope', 'ats'),
  ('en-focus-shift', 37, 'sidebar-right', 'jetbrains', 'modern'),
  ('en-aurel-desk', 35, 'banner-split', 'sourcesans', 'professional'),
  ('en-bold-desk', 16, 'ats-pure', 'cormorant', 'minimal'),
  ('en-civic-desk', 48, 'classic-boxed', 'dmsans', 'creative'),
  ('en-dawn-desk', 58, 'sidebar-dark', 'playfair', 'executive'),
  ('en-elite-desk', 24, 'sidebar-left', 'inter', 'student'),
  ('en-grand-desk', 44, 'banner-bd', 'plusjakarta', 'academic'),
  ('en-halo-desk', 13, 'bd-table', 'librebaskerville', 'ats'),
  ('en-ivy-desk', 35, 'minimal-teal', 'spacegrotesk', 'modern'),
  ('en-jade-desk', 32, 'sidebar-bars', 'merriweather', 'professional'),
  ('en-keen-desk', 16, 'ats-table', 'poppins', 'minimal'),
  ('en-lumen-desk', 49, 'timeline', 'outfit', 'creative'),
  ('en-mint-desk', 54, 'europass', 'robotoslab', 'executive'),
  ('en-noble-desk', 24, 'sidebar-right', 'ibmplex', 'student'),
  ('en-onyx-desk', 46, 'banner-split', 'lora', 'academic'),
  ('en-prime-desk', 10, 'ats-pure', 'montserrat', 'ats'),
  ('en-quill-desk', 36, 'classic-boxed', 'manrope', 'modern'),
  ('en-rise-desk', 33, 'sidebar-dark', 'jetbrains', 'professional'),
  ('en-swift-desk', 20, 'sidebar-left', 'sourcesans', 'minimal'),
  ('en-trust-desk', 51, 'banner-bd', 'cormorant', 'creative'),
  ('en-urban-desk', 55, 'bd-table', 'dmsans', 'executive'),
  ('en-vista-desk', 22, 'minimal-teal', 'playfair', 'student'),
  ('en-wave-desk', 43, 'sidebar-bars', 'inter', 'academic'),
  ('en-zen-desk', 10, 'ats-table', 'plusjakarta', 'ats'),
  ('en-apex-desk', 37, 'timeline', 'librebaskerville', 'modern'),
  ('en-focus-desk', 29, 'europass', 'spacegrotesk', 'professional'),
  ('en-aurel-zone', 20, 'sidebar-right', 'merriweather', 'minimal'),
  ('en-bold-zone', 53, 'banner-split', 'poppins', 'creative'),
  ('en-civic-zone', 52, 'ats-pure', 'outfit', 'executive'),
  ('en-dawn-zone', 23, 'classic-boxed', 'robotoslab', 'student'),
  ('en-elite-zone', 44, 'sidebar-dark', 'ibmplex', 'academic'),
  ('en-grand-zone', 14, 'sidebar-left', 'lora', 'ats'),
  ('en-halo-zone', 39, 'banner-bd', 'montserrat', 'modern'),
  ('en-ivy-zone', 30, 'bd-table', 'manrope', 'professional'),
  ('en-jade-zone', 18, 'minimal-teal', 'jetbrains', 'minimal'),
  ('en-keen-zone', 50, 'sidebar-bars', 'sourcesans', 'creative'),
  ('en-lumen-zone', 52, 'ats-table', 'cormorant', 'executive'),
  ('en-mint-zone', 24, 'timeline', 'dmsans', 'student'),
  ('en-noble-zone', 40, 'europass', 'playfair', 'academic'),
  ('en-onyx-zone', 14, 'sidebar-right', 'inter', 'ats'),
  ('en-prime-zone', 41, 'banner-split', 'plusjakarta', 'modern'),
  ('en-quill-zone', 27, 'ats-pure', 'librebaskerville', 'professional'),
  ('en-rise-zone', 19, 'classic-boxed', 'spacegrotesk', 'minimal'),
  ('en-swift-zone', 51, 'sidebar-dark', 'merriweather', 'creative'),
  ('en-trust-zone', 56, 'sidebar-left', 'poppins', 'executive'),
  ('en-urban-zone', 26, 'banner-bd', 'outfit', 'student'),
  ('en-vista-zone', 41, 'bd-table', 'robotoslab', 'academic'),
  ('en-wave-zone', 12, 'minimal-teal', 'ibmplex', 'ats'),
  ('en-zen-zone', 38, 'sidebar-bars', 'lora', 'modern'),
  ('en-apex-zone', 27, 'ats-table', 'montserrat', 'professional'),
  ('en-focus-zone', 20, 'timeline', 'manrope', 'minimal'),
  ('en-aurel-hub', 47, 'europass', 'jetbrains', 'creative'),
  ('en-bold-hub', 56, 'sidebar-right', 'sourcesans', 'executive'),
  ('en-civic-hub', 28, 'banner-split', 'cormorant', 'student'),
  ('en-dawn-hub', 38, 'ats-pure', 'dmsans', 'academic'),
  ('en-elite-hub', 13, 'classic-boxed', 'playfair', 'ats'),
  ('en-grand-hub', 39, 'sidebar-dark', 'inter', 'modern'),
  ('en-halo-hub', 31, 'sidebar-left', 'plusjakarta', 'professional'),
  ('en-ivy-hub', 22, 'banner-bd', 'librebaskerville', 'minimal'),
  ('en-jade-hub', 48, 'bd-table', 'spacegrotesk', 'creative'),
  ('en-keen-hub', 54, 'minimal-teal', 'merriweather', 'executive'),
  ('en-lumen-hub', 25, 'sidebar-bars', 'poppins', 'student'),
  ('en-mint-hub', 38, 'ats-table', 'outfit', 'academic'),
  ('en-noble-hub', 14, 'timeline', 'robotoslab', 'ats'),
  ('en-onyx-hub', 35, 'europass', 'ibmplex', 'modern'),
  ('en-prime-hub', 31, 'sidebar-right', 'lora', 'professional'),
  ('en-quill-hub', 24, 'banner-split', 'montserrat', 'minimal'),
  ('en-rise-hub', 45, 'ats-pure', 'manrope', 'creative'),
  ('en-swift-hub', 55, 'classic-boxed', 'jetbrains', 'executive'),
  ('en-trust-hub', 26, 'sidebar-dark', 'sourcesans', 'student'),
  ('en-urban-hub', 42, 'sidebar-left', 'cormorant', 'academic'),
  ('en-vista-hub', 16, 'banner-bd', 'dmsans', 'ats'),
  ('en-wave-hub', 36, 'bd-table', 'playfair', 'modern'),
  ('en-zen-hub', 29, 'minimal-teal', 'inter', 'professional'),
  ('en-apex-hub', 21, 'sidebar-bars', 'plusjakarta', 'minimal'),
  ('en-focus-hub', 45, 'ats-table', 'librebaskerville', 'creative'),
  ('bn-001', 47, 'minimal-teal', 'anek', 'creative'),
  ('bn-002', 54, 'europass', 'tirobangla', 'executive'),
  ('bn-003', 23, 'classic-boxed', 'hind', 'student'),
  ('bn-004', 41, 'bd-table', 'notobangla', 'academic'),
  ('bn-005', 14, 'timeline', 'notoserifbangla', 'ats'),
  ('bn-006', 33, 'ats-pure', 'baloo', 'modern'),
  ('bn-007', 33, 'banner-bd', 'anek', 'professional'),
  ('bn-008', 16, 'ats-table', 'tirobangla', 'minimal'),
  ('bn-009', 53, 'banner-split', 'hind', 'creative'),
  ('bn-010', 56, 'sidebar-left', 'notobangla', 'executive'),
  ('bn-011', 25, 'sidebar-bars', 'notoserifbangla', 'student'),
  ('bn-012', 42, 'sidebar-right', 'baloo', 'academic'),
  ('bn-013', 16, 'sidebar-dark', 'anek', 'ats'),
  ('bn-014', 35, 'minimal-teal', 'tirobangla', 'modern'),
  ('bn-015', 29, 'europass', 'hind', 'professional'),
  ('bn-016', 19, 'classic-boxed', 'notobangla', 'minimal'),
  ('bn-017', 48, 'bd-table', 'notoserifbangla', 'creative'),
  ('bn-018', 56, 'timeline', 'baloo', 'executive'),
  ('bn-019', 20, 'ats-pure', 'anek', 'student'),
  ('bn-020', 44, 'banner-bd', 'tirobangla', 'academic'),
  ('bn-021', 10, 'ats-table', 'hind', 'ats'),
  ('bn-022', 41, 'banner-split', 'notobangla', 'modern'),
  ('bn-023', 31, 'sidebar-left', 'notoserifbangla', 'professional'),
  ('bn-024', 21, 'sidebar-bars', 'baloo', 'minimal'),
  ('bn-025', 49, 'sidebar-right', 'anek', 'creative'),
  ('bn-026', 58, 'sidebar-dark', 'tirobangla', 'executive'),
  ('bn-027', 22, 'minimal-teal', 'hind', 'student'),
  ('bn-028', 40, 'europass', 'notobangla', 'academic'),
  ('bn-029', 13, 'classic-boxed', 'notoserifbangla', 'ats'),
  ('bn-030', 36, 'bd-table', 'baloo', 'modern'),
  ('bn-031', 31, 'timeline', 'anek', 'professional'),
  ('bn-032', 16, 'ats-pure', 'tirobangla', 'minimal'),
  ('bn-033', 51, 'banner-bd', 'hind', 'creative'),
  ('bn-034', 52, 'ats-table', 'notobangla', 'executive'),
  ('bn-035', 28, 'banner-split', 'notoserifbangla', 'student'),
  ('bn-036', 42, 'sidebar-left', 'baloo', 'academic'),
  ('bn-037', 15, 'sidebar-bars', 'anek', 'ats'),
  ('bn-038', 37, 'sidebar-right', 'tirobangla', 'modern'),
  ('bn-039', 33, 'sidebar-dark', 'hind', 'professional'),
  ('bn-040', 18, 'minimal-teal', 'notobangla', 'minimal'),
  ('bn-041', 47, 'europass', 'notoserifbangla', 'creative'),
  ('bn-042', 55, 'classic-boxed', 'baloo', 'executive'),
  ('bn-043', 23, 'bd-table', 'anek', 'student'),
  ('bn-044', 42, 'timeline', 'tirobangla', 'academic'),
  ('bn-045', 10, 'ats-pure', 'hind', 'ats'),
  ('bn-046', 39, 'banner-bd', 'notobangla', 'modern'),
  ('bn-047', 27, 'ats-table', 'notoserifbangla', 'professional'),
  ('bn-048', 24, 'banner-split', 'baloo', 'minimal'),
  ('bn-049', 49, 'sidebar-left', 'anek', 'creative'),
  ('bn-050', 57, 'sidebar-bars', 'tirobangla', 'executive'),
  ('bn-051', 24, 'sidebar-right', 'hind', 'student'),
  ('bn-052', 44, 'sidebar-dark', 'notobangla', 'academic'),
  ('bn-053', 12, 'minimal-teal', 'notoserifbangla', 'ats'),
  ('bn-054', 35, 'europass', 'baloo', 'modern'),
  ('bn-055', 30, 'classic-boxed', 'anek', 'professional'),
  ('bn-056', 19, 'bd-table', 'tirobangla', 'minimal'),
  ('bn-057', 49, 'timeline', 'hind', 'creative'),
  ('bn-058', 52, 'ats-pure', 'notobangla', 'executive'),
  ('bn-059', 26, 'banner-bd', 'notoserifbangla', 'student'),
  ('bn-060', 38, 'ats-table', 'baloo', 'academic'),
  ('bn-061', 18, 'banner-split', 'anek', 'ats'),
  ('bn-062', 37, 'sidebar-left', 'tirobangla', 'modern'),
  ('bn-063', 32, 'sidebar-bars', 'hind', 'professional'),
  ('bn-064', 20, 'sidebar-right', 'notobangla', 'minimal'),
  ('bn-065', 51, 'sidebar-dark', 'notoserifbangla', 'creative'),
  ('bn-066', 54, 'minimal-teal', 'baloo', 'executive'),
  ('bn-067', 22, 'europass', 'anek', 'student'),
  ('bn-068', 41, 'classic-boxed', 'tirobangla', 'academic'),
  ('bn-069', 13, 'bd-table', 'hind', 'ats'),
  ('bn-070', 37, 'timeline', 'notobangla', 'modern'),
  ('bn-071', 27, 'ats-pure', 'notoserifbangla', 'professional'),
  ('bn-072', 22, 'banner-bd', 'baloo', 'minimal'),
  ('bn-073', 45, 'ats-table', 'anek', 'creative'),
  ('bn-074', 60, 'banner-split', 'tirobangla', 'executive'),
  ('bn-075', 24, 'sidebar-left', 'hind', 'student'),
  ('bn-076', 43, 'sidebar-bars', 'notobangla', 'academic'),
  ('bn-077', 14, 'sidebar-right', 'notoserifbangla', 'ats'),
  ('bn-078', 39, 'sidebar-dark', 'baloo', 'modern'),
  ('bn-079', 29, 'minimal-teal', 'anek', 'professional'),
  ('bn-080', 18, 'europass', 'tirobangla', 'minimal'),
  ('bn-081', 48, 'classic-boxed', 'hind', 'creative'),
  ('bn-082', 55, 'bd-table', 'notobangla', 'executive'),
  ('bn-083', 24, 'timeline', 'notoserifbangla', 'student'),
  ('bn-084', 38, 'ats-pure', 'baloo', 'academic'),
  ('bn-085', 16, 'banner-bd', 'anek', 'ats'),
  ('bn-086', 33, 'ats-table', 'tirobangla', 'modern'),
  ('bn-087', 35, 'banner-split', 'hind', 'professional'),
  ('bn-088', 20, 'sidebar-left', 'notobangla', 'minimal'),
  ('bn-089', 50, 'sidebar-bars', 'notoserifbangla', 'creative'),
  ('bn-090', 56, 'sidebar-right', 'baloo', 'executive'),
  ('bn-091', 26, 'sidebar-dark', 'anek', 'student'),
  ('bn-092', 40, 'minimal-teal', 'tirobangla', 'academic'),
  ('bn-093', 12, 'europass', 'hind', 'ats'),
  ('bn-094', 36, 'classic-boxed', 'notobangla', 'modern'),
  ('bn-095', 30, 'bd-table', 'notoserifbangla', 'professional'),
  ('bn-096', 20, 'timeline', 'baloo', 'minimal'),
  ('bn-097', 45, 'ats-pure', 'anek', 'creative'),
  ('bn-098', 58, 'banner-bd', 'tirobangla', 'executive'),
  ('bn-099', 20, 'ats-table', 'hind', 'student'),
  ('bn-100', 46, 'banner-split', 'notobangla', 'academic'),
  ('bn-101', 14, 'sidebar-left', 'notoserifbangla', 'ats'),
  ('bn-102', 38, 'sidebar-bars', 'baloo', 'modern'),
  ('bn-103', 31, 'sidebar-right', 'anek', 'professional'),
  ('bn-104', 22, 'sidebar-dark', 'tirobangla', 'minimal'),
  ('bn-105', 47, 'minimal-teal', 'hind', 'creative'),
  ('bn-106', 54, 'europass', 'notobangla', 'executive'),
  ('bn-107', 23, 'classic-boxed', 'notoserifbangla', 'student'),
  ('bn-108', 41, 'bd-table', 'baloo', 'academic'),
  ('bn-109', 14, 'timeline', 'anek', 'ats'),
  ('bn-110', 33, 'ats-pure', 'tirobangla', 'modern'),
  ('bn-111', 33, 'banner-bd', 'hind', 'professional'),
  ('bn-112', 16, 'ats-table', 'notobangla', 'minimal'),
  ('bn-113', 53, 'banner-split', 'notoserifbangla', 'creative'),
  ('bn-114', 56, 'sidebar-left', 'baloo', 'executive'),
  ('bn-115', 25, 'sidebar-bars', 'anek', 'student'),
  ('bn-116', 42, 'sidebar-right', 'tirobangla', 'academic'),
  ('bn-117', 16, 'sidebar-dark', 'hind', 'ats'),
  ('bn-118', 35, 'minimal-teal', 'notobangla', 'modern'),
  ('bn-119', 29, 'europass', 'notoserifbangla', 'professional'),
  ('bn-120', 19, 'classic-boxed', 'baloo', 'minimal'),
  ('bn-121', 48, 'bd-table', 'anek', 'creative'),
  ('bn-122', 56, 'timeline', 'tirobangla', 'executive'),
  ('bn-123', 20, 'ats-pure', 'hind', 'student'),
  ('bn-124', 44, 'banner-bd', 'notobangla', 'academic'),
  ('bn-125', 10, 'ats-table', 'notoserifbangla', 'ats'),
  ('bn-126', 41, 'banner-split', 'baloo', 'modern'),
  ('bn-127', 31, 'sidebar-left', 'anek', 'professional'),
  ('bn-128', 21, 'sidebar-bars', 'tirobangla', 'minimal'),
  ('bn-129', 49, 'sidebar-right', 'hind', 'creative'),
  ('bn-130', 58, 'sidebar-dark', 'notobangla', 'executive'),
  ('bn-131', 22, 'minimal-teal', 'notoserifbangla', 'student'),
  ('bn-132', 40, 'europass', 'baloo', 'academic'),
  ('bn-133', 13, 'classic-boxed', 'anek', 'ats'),
  ('bn-134', 36, 'bd-table', 'tirobangla', 'modern'),
  ('bn-135', 31, 'timeline', 'hind', 'professional'),
  ('bn-136', 16, 'ats-pure', 'notobangla', 'minimal'),
  ('bn-137', 51, 'banner-bd', 'notoserifbangla', 'creative'),
  ('bn-138', 52, 'ats-table', 'baloo', 'executive'),
  ('bn-139', 28, 'banner-split', 'anek', 'student'),
  ('bn-140', 42, 'sidebar-left', 'tirobangla', 'academic'),
  ('bn-141', 15, 'sidebar-bars', 'hind', 'ats'),
  ('bn-142', 37, 'sidebar-right', 'notobangla', 'modern'),
  ('bn-143', 33, 'sidebar-dark', 'notoserifbangla', 'professional'),
  ('bn-144', 18, 'minimal-teal', 'baloo', 'minimal'),
  ('bn-145', 47, 'europass', 'anek', 'creative'),
  ('bn-146', 55, 'classic-boxed', 'tirobangla', 'executive'),
  ('bn-147', 23, 'bd-table', 'hind', 'student'),
  ('bn-148', 42, 'timeline', 'notobangla', 'academic'),
  ('bn-149', 10, 'ats-pure', 'notoserifbangla', 'ats'),
  ('bn-150', 39, 'banner-bd', 'baloo', 'modern'),
  ('bn-151', 27, 'ats-table', 'anek', 'professional'),
  ('bn-152', 24, 'banner-split', 'tirobangla', 'minimal'),
  ('bn-153', 49, 'sidebar-left', 'hind', 'creative'),
  ('bn-154', 57, 'sidebar-bars', 'notobangla', 'executive'),
  ('bn-155', 24, 'sidebar-right', 'notoserifbangla', 'student'),
  ('bn-156', 44, 'sidebar-dark', 'baloo', 'academic'),
  ('bn-157', 12, 'minimal-teal', 'anek', 'ats'),
  ('bn-158', 35, 'europass', 'tirobangla', 'modern'),
  ('bn-159', 30, 'classic-boxed', 'hind', 'professional'),
  ('bn-160', 19, 'bd-table', 'notobangla', 'minimal'),
  ('bn-161', 49, 'timeline', 'notoserifbangla', 'creative'),
  ('bn-162', 52, 'ats-pure', 'baloo', 'executive'),
  ('bn-163', 26, 'banner-bd', 'anek', 'student'),
  ('bn-164', 38, 'ats-table', 'tirobangla', 'academic'),
  ('bn-165', 18, 'banner-split', 'hind', 'ats'),
  ('bn-166', 37, 'sidebar-left', 'notobangla', 'modern'),
  ('bn-167', 32, 'sidebar-bars', 'notoserifbangla', 'professional'),
  ('bn-168', 20, 'sidebar-right', 'baloo', 'minimal'),
  ('bn-169', 51, 'sidebar-dark', 'anek', 'creative'),
  ('bn-170', 54, 'minimal-teal', 'tirobangla', 'executive'),
  ('bn-171', 22, 'europass', 'hind', 'student'),
  ('bn-172', 41, 'classic-boxed', 'notobangla', 'academic'),
  ('bn-173', 13, 'bd-table', 'notoserifbangla', 'ats'),
  ('bn-174', 37, 'timeline', 'baloo', 'modern'),
  ('bn-175', 27, 'ats-pure', 'anek', 'professional'),
  ('bn-176', 22, 'banner-bd', 'tirobangla', 'minimal'),
  ('bn-177', 45, 'ats-table', 'hind', 'creative'),
  ('bn-178', 60, 'banner-split', 'notobangla', 'executive'),
  ('bn-179', 24, 'sidebar-left', 'notoserifbangla', 'student'),
  ('bn-180', 43, 'sidebar-bars', 'baloo', 'academic'),
  ('bn-181', 14, 'sidebar-right', 'anek', 'ats'),
  ('bn-182', 39, 'sidebar-dark', 'tirobangla', 'modern'),
  ('bn-183', 29, 'minimal-teal', 'hind', 'professional'),
  ('bn-184', 18, 'europass', 'notobangla', 'minimal'),
  ('bn-185', 48, 'classic-boxed', 'notoserifbangla', 'creative'),
  ('bn-186', 55, 'bd-table', 'baloo', 'executive'),
  ('bn-187', 24, 'timeline', 'anek', 'student'),
  ('bn-188', 38, 'ats-pure', 'tirobangla', 'academic'),
  ('bn-189', 16, 'banner-bd', 'hind', 'ats'),
  ('bn-190', 33, 'ats-table', 'notobangla', 'modern'),
  ('bn-191', 35, 'banner-split', 'notoserifbangla', 'professional'),
  ('bn-192', 20, 'sidebar-left', 'baloo', 'minimal'),
  ('bn-193', 50, 'sidebar-bars', 'anek', 'creative'),
  ('bn-194', 56, 'sidebar-right', 'tirobangla', 'executive'),
  ('bn-195', 26, 'sidebar-dark', 'hind', 'student'),
  ('bn-196', 40, 'minimal-teal', 'notobangla', 'academic'),
  ('bn-197', 12, 'europass', 'notoserifbangla', 'ats'),
  ('bn-198', 36, 'classic-boxed', 'baloo', 'modern'),
  ('bn-199', 30, 'bd-table', 'anek', 'professional'),
  ('bn-200', 20, 'timeline', 'tirobangla', 'minimal'),
  ('bn-201', 45, 'ats-pure', 'hind', 'creative'),
  ('bn-202', 58, 'banner-bd', 'notobangla', 'executive'),
  ('bn-203', 20, 'ats-table', 'notoserifbangla', 'student'),
  ('bn-204', 46, 'banner-split', 'baloo', 'academic'),
  ('bn-205', 14, 'sidebar-left', 'anek', 'ats'),
  ('bn-206', 38, 'sidebar-bars', 'tirobangla', 'modern'),
  ('bn-207', 31, 'sidebar-right', 'hind', 'professional'),
  ('bn-208', 22, 'sidebar-dark', 'notobangla', 'minimal'),
  ('bn-209', 47, 'minimal-teal', 'notoserifbangla', 'creative'),
  ('bn-210', 54, 'europass', 'baloo', 'executive'),
  ('bn-211', 23, 'classic-boxed', 'anek', 'student'),
  ('bn-212', 41, 'bd-table', 'tirobangla', 'academic'),
  ('bn-213', 14, 'timeline', 'hind', 'ats'),
  ('bn-214', 33, 'ats-pure', 'notobangla', 'modern'),
  ('bn-215', 33, 'banner-bd', 'notoserifbangla', 'professional'),
  ('bn-216', 16, 'ats-table', 'baloo', 'minimal'),
  ('bn-217', 53, 'banner-split', 'anek', 'creative'),
  ('bn-218', 56, 'sidebar-left', 'tirobangla', 'executive'),
  ('bn-219', 25, 'sidebar-bars', 'hind', 'student'),
  ('bn-220', 42, 'sidebar-right', 'notobangla', 'academic'),
  ('bn-221', 16, 'sidebar-dark', 'notoserifbangla', 'ats'),
  ('bn-222', 35, 'minimal-teal', 'baloo', 'modern'),
  ('bn-223', 29, 'europass', 'anek', 'professional'),
  ('bn-224', 19, 'classic-boxed', 'tirobangla', 'minimal'),
  ('bn-225', 48, 'bd-table', 'hind', 'creative'),
  ('bn-226', 56, 'timeline', 'notobangla', 'executive'),
  ('bn-227', 20, 'ats-pure', 'notoserifbangla', 'student'),
  ('bn-228', 44, 'banner-bd', 'baloo', 'academic'),
  ('bn-229', 10, 'ats-table', 'anek', 'ats'),
  ('bn-230', 41, 'banner-split', 'tirobangla', 'modern'),
  ('bn-231', 31, 'sidebar-left', 'hind', 'professional'),
  ('bn-232', 21, 'sidebar-bars', 'notobangla', 'minimal'),
  ('bn-233', 49, 'sidebar-right', 'notoserifbangla', 'creative'),
  ('bn-234', 58, 'sidebar-dark', 'baloo', 'executive'),
  ('bn-235', 22, 'minimal-teal', 'anek', 'student'),
  ('bn-236', 40, 'europass', 'tirobangla', 'academic'),
  ('bn-237', 13, 'classic-boxed', 'hind', 'ats'),
  ('bn-238', 36, 'bd-table', 'notobangla', 'modern'),
  ('bn-239', 31, 'timeline', 'notoserifbangla', 'professional'),
  ('bn-240', 16, 'ats-pure', 'baloo', 'minimal'),
  ('bn-241', 51, 'banner-bd', 'anek', 'creative'),
  ('bn-242', 52, 'ats-table', 'tirobangla', 'executive'),
  ('bn-243', 28, 'banner-split', 'hind', 'student'),
  ('bn-244', 42, 'sidebar-left', 'notobangla', 'academic'),
  ('bn-245', 15, 'sidebar-bars', 'notoserifbangla', 'ats'),
  ('bn-246', 37, 'sidebar-right', 'baloo', 'modern'),
  ('bn-247', 33, 'sidebar-dark', 'anek', 'professional'),
  ('bn-248', 18, 'minimal-teal', 'tirobangla', 'minimal'),
  ('bn-249', 47, 'europass', 'hind', 'creative'),
  ('bn-250', 55, 'classic-boxed', 'notobangla', 'executive'),
  ('bn-251', 23, 'bd-table', 'notoserifbangla', 'student'),
  ('bn-252', 42, 'timeline', 'baloo', 'academic'),
  ('bn-253', 10, 'ats-pure', 'anek', 'ats'),
  ('bn-254', 39, 'banner-bd', 'tirobangla', 'modern'),
  ('bn-255', 27, 'ats-table', 'hind', 'professional'),
  ('bn-256', 24, 'banner-split', 'notobangla', 'minimal'),
  ('bn-257', 49, 'sidebar-left', 'notoserifbangla', 'creative'),
  ('bn-258', 57, 'sidebar-bars', 'baloo', 'executive'),
  ('bn-259', 24, 'sidebar-right', 'anek', 'student'),
  ('bn-260', 44, 'sidebar-dark', 'tirobangla', 'academic'),
  ('bn-261', 12, 'minimal-teal', 'hind', 'ats'),
  ('bn-262', 35, 'europass', 'notobangla', 'modern'),
  ('bn-263', 30, 'classic-boxed', 'notoserifbangla', 'professional'),
  ('bn-264', 19, 'bd-table', 'baloo', 'minimal'),
  ('bn-265', 49, 'timeline', 'anek', 'creative'),
  ('bn-266', 52, 'ats-pure', 'tirobangla', 'executive'),
  ('bn-267', 26, 'banner-bd', 'hind', 'student'),
  ('bn-268', 38, 'ats-table', 'notobangla', 'academic'),
  ('bn-269', 18, 'banner-split', 'notoserifbangla', 'ats'),
  ('bn-270', 37, 'sidebar-left', 'baloo', 'modern'),
  ('bn-271', 32, 'sidebar-bars', 'anek', 'professional'),
  ('bn-272', 20, 'sidebar-right', 'tirobangla', 'minimal'),
  ('bn-273', 51, 'sidebar-dark', 'hind', 'creative'),
  ('bn-274', 54, 'minimal-teal', 'notobangla', 'executive'),
  ('bn-275', 22, 'europass', 'notoserifbangla', 'student'),
  ('bn-276', 41, 'classic-boxed', 'baloo', 'academic'),
  ('bn-277', 13, 'bd-table', 'anek', 'ats'),
  ('bn-278', 37, 'timeline', 'tirobangla', 'modern'),
  ('bn-279', 27, 'ats-pure', 'hind', 'professional'),
  ('bn-280', 22, 'banner-bd', 'notobangla', 'minimal'),
  ('bn-281', 45, 'ats-table', 'notoserifbangla', 'creative'),
  ('bn-282', 60, 'banner-split', 'baloo', 'executive'),
  ('bn-283', 24, 'sidebar-left', 'anek', 'student'),
  ('bn-284', 43, 'sidebar-bars', 'tirobangla', 'academic'),
  ('bn-285', 14, 'sidebar-right', 'hind', 'ats'),
  ('bn-286', 39, 'sidebar-dark', 'notobangla', 'modern'),
  ('bn-287', 29, 'minimal-teal', 'notoserifbangla', 'professional'),
  ('bn-288', 18, 'europass', 'baloo', 'minimal'),
  ('bn-289', 48, 'classic-boxed', 'anek', 'creative'),
  ('bn-290', 55, 'bd-table', 'tirobangla', 'executive'),
  ('bn-291', 24, 'timeline', 'hind', 'student'),
  ('bn-292', 38, 'ats-pure', 'notobangla', 'academic'),
  ('bn-293', 16, 'banner-bd', 'notoserifbangla', 'ats'),
  ('bn-294', 33, 'ats-table', 'baloo', 'modern'),
  ('bn-295', 35, 'banner-split', 'anek', 'professional'),
  ('bn-296', 20, 'sidebar-left', 'tirobangla', 'minimal'),
  ('bn-297', 50, 'sidebar-bars', 'hind', 'creative'),
  ('bn-298', 56, 'sidebar-right', 'notobangla', 'executive'),
  ('bn-299', 26, 'sidebar-dark', 'notoserifbangla', 'student'),
  ('bn-300', 40, 'minimal-teal', 'baloo', 'academic'),
  ('bn-301', 12, 'europass', 'anek', 'ats'),
  ('bn-302', 36, 'classic-boxed', 'tirobangla', 'modern'),
  ('bn-303', 30, 'bd-table', 'hind', 'professional'),
  ('bn-304', 20, 'timeline', 'notobangla', 'minimal'),
  ('bn-305', 45, 'ats-pure', 'notoserifbangla', 'creative'),
  ('bn-306', 58, 'banner-bd', 'baloo', 'executive'),
  ('bn-307', 20, 'ats-table', 'anek', 'student'),
  ('bn-308', 46, 'banner-split', 'tirobangla', 'academic'),
  ('bn-309', 14, 'sidebar-left', 'hind', 'ats'),
  ('bn-310', 38, 'sidebar-bars', 'notobangla', 'modern'),
  ('bn-311', 31, 'sidebar-right', 'notoserifbangla', 'professional'),
  ('bn-312', 22, 'sidebar-dark', 'baloo', 'minimal'),
  ('bn-313', 47, 'minimal-teal', 'anek', 'creative'),
  ('bn-314', 54, 'europass', 'tirobangla', 'executive'),
  ('bn-315', 23, 'classic-boxed', 'hind', 'student'),
  ('bn-316', 41, 'bd-table', 'notobangla', 'academic'),
  ('bn-317', 14, 'timeline', 'notoserifbangla', 'ats'),
  ('bn-318', 33, 'ats-pure', 'baloo', 'modern'),
  ('bn-319', 33, 'banner-bd', 'anek', 'professional'),
  ('bn-320', 16, 'ats-table', 'tirobangla', 'minimal'),
  ('bn-321', 53, 'banner-split', 'hind', 'creative'),
  ('bn-322', 56, 'sidebar-left', 'notobangla', 'executive'),
  ('bn-323', 25, 'sidebar-bars', 'notoserifbangla', 'student'),
  ('bn-324', 42, 'sidebar-right', 'baloo', 'academic'),
  ('bn-325', 16, 'sidebar-dark', 'anek', 'ats'),
  ('bn-326', 35, 'minimal-teal', 'tirobangla', 'modern'),
  ('bn-327', 29, 'europass', 'hind', 'professional'),
  ('bn-328', 19, 'classic-boxed', 'notobangla', 'minimal'),
  ('bn-329', 48, 'bd-table', 'notoserifbangla', 'creative'),
  ('bn-330', 56, 'timeline', 'baloo', 'executive'),
  ('bn-331', 20, 'ats-pure', 'anek', 'student'),
  ('bn-332', 44, 'banner-bd', 'tirobangla', 'academic'),
  ('bn-333', 10, 'ats-table', 'hind', 'ats'),
  ('bn-334', 41, 'banner-split', 'notobangla', 'modern'),
  ('bn-335', 31, 'sidebar-left', 'notoserifbangla', 'professional'),
  ('bn-336', 21, 'sidebar-bars', 'baloo', 'minimal'),
  ('bn-337', 49, 'sidebar-right', 'anek', 'creative'),
  ('bn-338', 58, 'sidebar-dark', 'tirobangla', 'executive'),
  ('bn-339', 22, 'minimal-teal', 'hind', 'student'),
  ('bn-340', 40, 'europass', 'notobangla', 'academic'),
  ('bn-341', 13, 'classic-boxed', 'notoserifbangla', 'ats'),
  ('bn-342', 36, 'bd-table', 'baloo', 'modern'),
  ('bn-343', 31, 'timeline', 'anek', 'professional'),
  ('bn-344', 16, 'ats-pure', 'tirobangla', 'minimal'),
  ('bn-345', 51, 'banner-bd', 'hind', 'creative'),
  ('bn-346', 52, 'ats-table', 'notobangla', 'executive'),
  ('bn-347', 28, 'banner-split', 'notoserifbangla', 'student'),
  ('bn-348', 42, 'sidebar-left', 'baloo', 'academic'),
  ('bn-349', 15, 'sidebar-bars', 'anek', 'ats'),
  ('bn-350', 37, 'sidebar-right', 'tirobangla', 'modern'),
  ('bn-351', 33, 'sidebar-dark', 'hind', 'professional'),
  ('bn-352', 18, 'minimal-teal', 'notobangla', 'minimal'),
  ('bn-353', 47, 'europass', 'notoserifbangla', 'creative'),
  ('bn-354', 55, 'classic-boxed', 'baloo', 'executive'),
  ('bn-355', 23, 'bd-table', 'anek', 'student'),
  ('bn-356', 42, 'timeline', 'tirobangla', 'academic'),
  ('bn-357', 10, 'ats-pure', 'hind', 'ats'),
  ('bn-358', 39, 'banner-bd', 'notobangla', 'modern'),
  ('bn-359', 27, 'ats-table', 'notoserifbangla', 'professional'),
  ('bn-360', 24, 'banner-split', 'baloo', 'minimal'),
  ('bn-361', 49, 'sidebar-left', 'anek', 'creative'),
  ('bn-362', 57, 'sidebar-bars', 'tirobangla', 'executive'),
  ('bn-363', 24, 'sidebar-right', 'hind', 'student'),
  ('bn-364', 44, 'sidebar-dark', 'notobangla', 'academic'),
  ('bn-365', 12, 'minimal-teal', 'notoserifbangla', 'ats'),
  ('bn-366', 35, 'europass', 'baloo', 'modern'),
  ('bn-367', 30, 'classic-boxed', 'anek', 'professional'),
  ('bn-368', 19, 'bd-table', 'tirobangla', 'minimal'),
  ('bn-369', 49, 'timeline', 'hind', 'creative'),
  ('bn-370', 52, 'ats-pure', 'notobangla', 'executive'),
  ('bn-371', 26, 'banner-bd', 'notoserifbangla', 'student'),
  ('bn-372', 38, 'ats-table', 'baloo', 'academic'),
  ('bn-373', 18, 'banner-split', 'anek', 'ats'),
  ('bn-374', 37, 'sidebar-left', 'tirobangla', 'modern'),
  ('bn-375', 32, 'sidebar-bars', 'hind', 'professional'),
  ('bn-376', 20, 'sidebar-right', 'notobangla', 'minimal'),
  ('bn-377', 51, 'sidebar-dark', 'notoserifbangla', 'creative'),
  ('bn-378', 54, 'minimal-teal', 'baloo', 'executive'),
  ('bn-379', 22, 'europass', 'anek', 'student'),
  ('bn-380', 41, 'classic-boxed', 'tirobangla', 'academic'),
  ('bn-381', 13, 'bd-table', 'hind', 'ats'),
  ('bn-382', 37, 'timeline', 'notobangla', 'modern'),
  ('bn-383', 27, 'ats-pure', 'notoserifbangla', 'professional'),
  ('bn-384', 22, 'banner-bd', 'baloo', 'minimal'),
  ('bn-385', 45, 'ats-table', 'anek', 'creative'),
  ('bn-386', 60, 'banner-split', 'tirobangla', 'executive'),
  ('bn-387', 24, 'sidebar-left', 'hind', 'student'),
  ('bn-388', 43, 'sidebar-bars', 'notobangla', 'academic'),
  ('bn-389', 14, 'sidebar-right', 'notoserifbangla', 'ats'),
  ('bn-390', 39, 'sidebar-dark', 'baloo', 'modern'),
  ('bn-391', 29, 'minimal-teal', 'anek', 'professional'),
  ('bn-392', 18, 'europass', 'tirobangla', 'minimal'),
  ('bn-393', 48, 'classic-boxed', 'hind', 'creative'),
  ('bn-394', 55, 'bd-table', 'notobangla', 'executive'),
  ('bn-395', 24, 'timeline', 'notoserifbangla', 'student'),
  ('bn-396', 38, 'ats-pure', 'baloo', 'academic'),
  ('bn-397', 16, 'banner-bd', 'anek', 'ats'),
  ('bn-398', 33, 'ats-table', 'tirobangla', 'modern'),
  ('bn-399', 35, 'banner-split', 'hind', 'professional'),
  ('bn-400', 20, 'sidebar-left', 'notobangla', 'minimal'),
  ('bn-401', 50, 'sidebar-bars', 'notoserifbangla', 'creative'),
  ('bn-402', 56, 'sidebar-right', 'baloo', 'executive'),
  ('bn-403', 26, 'sidebar-dark', 'anek', 'student'),
  ('bn-404', 40, 'minimal-teal', 'tirobangla', 'academic'),
  ('bn-405', 12, 'europass', 'hind', 'ats'),
  ('bn-406', 36, 'classic-boxed', 'notobangla', 'modern'),
  ('bn-407', 30, 'bd-table', 'notoserifbangla', 'professional'),
  ('bn-408', 20, 'timeline', 'baloo', 'minimal'),
  ('bn-409', 45, 'ats-pure', 'anek', 'creative'),
  ('bn-410', 58, 'banner-bd', 'tirobangla', 'executive'),
  ('bn-411', 20, 'ats-table', 'hind', 'student'),
  ('bn-412', 46, 'banner-split', 'notobangla', 'academic'),
  ('bn-413', 14, 'sidebar-left', 'notoserifbangla', 'ats'),
  ('bn-414', 38, 'sidebar-bars', 'baloo', 'modern'),
  ('bn-415', 31, 'sidebar-right', 'anek', 'professional'),
  ('bn-416', 22, 'sidebar-dark', 'tirobangla', 'minimal'),
  ('bn-417', 47, 'minimal-teal', 'hind', 'creative'),
  ('bn-418', 54, 'europass', 'notobangla', 'executive'),
  ('bn-419', 23, 'classic-boxed', 'notoserifbangla', 'student'),
  ('bn-420', 41, 'bd-table', 'baloo', 'academic'),
  ('bn-421', 14, 'timeline', 'anek', 'ats'),
  ('bn-422', 33, 'ats-pure', 'tirobangla', 'modern'),
  ('bn-423', 33, 'banner-bd', 'hind', 'professional'),
  ('bn-424', 16, 'ats-table', 'notobangla', 'minimal'),
  ('bn-425', 53, 'banner-split', 'notoserifbangla', 'creative'),
  ('bn-426', 56, 'sidebar-left', 'baloo', 'executive'),
  ('bn-427', 25, 'sidebar-bars', 'anek', 'student'),
  ('bn-428', 42, 'sidebar-right', 'tirobangla', 'academic'),
  ('bn-429', 16, 'sidebar-dark', 'hind', 'ats'),
  ('bn-430', 35, 'minimal-teal', 'notobangla', 'modern'),
  ('bn-431', 29, 'europass', 'notoserifbangla', 'professional'),
  ('bn-432', 19, 'classic-boxed', 'baloo', 'minimal'),
  ('bn-433', 48, 'bd-table', 'anek', 'creative'),
  ('bn-434', 56, 'timeline', 'tirobangla', 'executive'),
  ('bn-435', 20, 'ats-pure', 'hind', 'student'),
  ('bn-436', 44, 'banner-bd', 'notobangla', 'academic'),
  ('bn-437', 10, 'ats-table', 'notoserifbangla', 'ats'),
  ('bn-438', 41, 'banner-split', 'baloo', 'modern'),
  ('bn-439', 31, 'sidebar-left', 'anek', 'professional'),
  ('bn-440', 21, 'sidebar-bars', 'tirobangla', 'minimal'),
  ('bn-441', 49, 'sidebar-right', 'hind', 'creative'),
  ('bn-442', 58, 'sidebar-dark', 'notobangla', 'executive'),
  ('bn-443', 22, 'minimal-teal', 'notoserifbangla', 'student'),
  ('bn-444', 40, 'europass', 'baloo', 'academic'),
  ('bn-445', 13, 'classic-boxed', 'anek', 'ats'),
  ('bn-446', 36, 'bd-table', 'tirobangla', 'modern'),
  ('bn-447', 31, 'timeline', 'hind', 'professional'),
  ('bn-448', 16, 'ats-pure', 'notobangla', 'minimal'),
  ('bn-449', 51, 'banner-bd', 'notoserifbangla', 'creative'),
  ('bn-450', 52, 'ats-table', 'baloo', 'executive'),
  ('bn-451', 28, 'banner-split', 'anek', 'student'),
  ('bn-452', 42, 'sidebar-left', 'tirobangla', 'academic'),
  ('bn-453', 15, 'sidebar-bars', 'hind', 'ats'),
  ('bn-454', 37, 'sidebar-right', 'notobangla', 'modern'),
  ('bn-455', 33, 'sidebar-dark', 'notoserifbangla', 'professional'),
  ('bn-456', 18, 'minimal-teal', 'baloo', 'minimal'),
  ('bn-457', 47, 'europass', 'anek', 'creative'),
  ('bn-458', 55, 'classic-boxed', 'tirobangla', 'executive'),
  ('bn-459', 23, 'bd-table', 'hind', 'student'),
  ('bn-460', 42, 'timeline', 'notobangla', 'academic'),
  ('bn-461', 10, 'ats-pure', 'notoserifbangla', 'ats'),
  ('bn-462', 39, 'banner-bd', 'baloo', 'modern'),
  ('bn-463', 27, 'ats-table', 'anek', 'professional'),
  ('bn-464', 24, 'banner-split', 'tirobangla', 'minimal'),
  ('bn-465', 49, 'sidebar-left', 'hind', 'creative'),
  ('bn-466', 57, 'sidebar-bars', 'notobangla', 'executive'),
  ('bn-467', 24, 'sidebar-right', 'notoserifbangla', 'student'),
  ('bn-468', 44, 'sidebar-dark', 'baloo', 'academic'),
  ('bn-469', 12, 'minimal-teal', 'anek', 'ats'),
  ('bn-470', 35, 'europass', 'tirobangla', 'modern'),
  ('bn-471', 30, 'classic-boxed', 'hind', 'professional'),
  ('bn-472', 19, 'bd-table', 'notobangla', 'minimal'),
  ('bn-473', 49, 'timeline', 'notoserifbangla', 'creative'),
  ('bn-474', 52, 'ats-pure', 'baloo', 'executive'),
  ('bn-475', 26, 'banner-bd', 'anek', 'student'),
  ('bn-476', 38, 'ats-table', 'tirobangla', 'academic'),
  ('bn-477', 18, 'banner-split', 'hind', 'ats'),
  ('bn-478', 37, 'sidebar-left', 'notobangla', 'modern'),
  ('bn-479', 32, 'sidebar-bars', 'notoserifbangla', 'professional'),
  ('bn-480', 20, 'sidebar-right', 'baloo', 'minimal'),
  ('bn-481', 51, 'sidebar-dark', 'anek', 'creative'),
  ('bn-482', 54, 'minimal-teal', 'tirobangla', 'executive'),
  ('bn-483', 22, 'europass', 'hind', 'student'),
  ('bn-484', 41, 'classic-boxed', 'notobangla', 'academic'),
  ('bn-485', 13, 'bd-table', 'notoserifbangla', 'ats'),
  ('bn-486', 37, 'timeline', 'baloo', 'modern'),
  ('bn-487', 27, 'ats-pure', 'anek', 'professional'),
  ('bn-488', 22, 'banner-bd', 'tirobangla', 'minimal'),
  ('bn-489', 45, 'ats-table', 'hind', 'creative'),
  ('bn-490', 60, 'banner-split', 'notobangla', 'executive'),
  ('bn-491', 24, 'sidebar-left', 'notoserifbangla', 'student'),
  ('bn-492', 43, 'sidebar-bars', 'baloo', 'academic'),
  ('bn-493', 14, 'sidebar-right', 'anek', 'ats'),
  ('bn-494', 39, 'sidebar-dark', 'tirobangla', 'modern'),
  ('bn-495', 29, 'minimal-teal', 'hind', 'professional'),
  ('bn-496', 18, 'europass', 'notobangla', 'minimal'),
  ('bn-497', 48, 'classic-boxed', 'notoserifbangla', 'creative'),
  ('bn-498', 55, 'bd-table', 'baloo', 'executive'),
  ('bn-499', 24, 'timeline', 'anek', 'student'),
  ('bn-500', 38, 'ats-pure', 'tirobangla', 'academic')
on conflict (template_id) do update
  set price = excluded.price,
      archetype = excluded.archetype,
      base_font = excluded.base_font,
      category = excluded.category,
      updated_at = now();

notify pgrst, 'reload schema';

-- CVNova — Appointment letters + Application letters (same as supabase/letters.sql)
-- ============================================================
-- CVNova — Appointment letters + Application letters (paid downloads)
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent). It is also included in supabase/setup.sql
-- and supabase/admin-panel.sql.
--
-- 500 appointment letters (big-company letterhead styles, ৳115–৳235 + ৳5
-- service): a bKash payment creates a PENDING request. The admin approves it
-- in the admin panel, then complete_download() issues the one-time token and
-- the clean PDF opens.
--
-- 500 application letters (plain black & white): fixed price ৳20 total, no
-- service charge. The request is auto-approved (status = 'approved') so the
-- PDF opens right away — no admin approval needed. The payment record still
-- appears in the admin panel (Approved, note "Auto-approved — Application
-- Letter") so the admin can check bKash later.
--
-- The amount is always calculated on the server from public.letter_prices;
-- the browser never sends an amount.
-- ============================================================

create table if not exists public.letter_prices (
  template_id text primary key,
  kind text not null check (kind in ('appointment', 'application')),
  price int not null check (price between 20 and 300),
  language text not null default 'en',
  name text,
  updated_at timestamptz not null default now()
);

alter table public.letter_prices enable row level security;
revoke all on public.letter_prices from anon, authenticated;

insert into public.letter_prices (template_id, kind, price, language, name) values
  ('ap-001', 'appointment', 155, 'en', 'Navy Crest — Software Engineer'),
  ('ap-002', 'appointment', 165, 'en', 'Navy Crest — IT Support Officer'),
  ('ap-003', 'appointment', 145, 'en', 'Navy Crest — Network Engineer'),
  ('ap-004', 'appointment', 155, 'en', 'Navy Crest — Graphic Designer'),
  ('ap-005', 'appointment', 165, 'en', 'Navy Crest — Digital Marketing Executive'),
  ('ap-006', 'appointment', 145, 'en', 'Navy Crest — Sales Executive'),
  ('ap-007', 'appointment', 155, 'en', 'Navy Crest — Marketing Executive'),
  ('ap-008', 'appointment', 165, 'en', 'Navy Crest — Medical Representative'),
  ('ap-009', 'appointment', 145, 'en', 'Navy Crest — Accountant'),
  ('ap-010', 'appointment', 155, 'en', 'Navy Crest — Finance Officer'),
  ('ap-011', 'appointment', 165, 'en', 'Navy Crest — Audit Officer'),
  ('ap-012', 'appointment', 145, 'en', 'Navy Crest — HR Officer'),
  ('ap-013', 'appointment', 155, 'en', 'Navy Crest — Admin Officer'),
  ('ap-014', 'appointment', 165, 'en', 'Navy Crest — Receptionist'),
  ('ap-015', 'appointment', 145, 'en', 'Navy Crest — Customer Service Representative'),
  ('ap-016', 'appointment', 155, 'en', 'Navy Crest — Call Center Agent'),
  ('ap-017', 'appointment', 165, 'en', 'Navy Crest — Data Entry Operator'),
  ('ap-018', 'appointment', 145, 'en', 'Navy Crest — Office Assistant'),
  ('ap-019', 'appointment', 155, 'en', 'Navy Crest — Cashier'),
  ('ap-020', 'appointment', 165, 'en', 'Navy Crest — Store Keeper'),
  ('ap-021', 'appointment', 145, 'en', 'Navy Crest — Warehouse Manager'),
  ('ap-022', 'appointment', 155, 'en', 'Navy Crest — Procurement Officer'),
  ('ap-023', 'appointment', 165, 'en', 'Navy Crest — Logistics Coordinator'),
  ('ap-024', 'appointment', 145, 'en', 'Navy Crest — Delivery Rider'),
  ('ap-025', 'appointment', 155, 'en', 'Navy Crest — Driver'),
  ('ap-026', 'appointment', 185, 'en', 'Royal Classic — Security Guard'),
  ('ap-027', 'appointment', 165, 'en', 'Royal Classic — Production Supervisor'),
  ('ap-028', 'appointment', 175, 'en', 'Royal Classic — Quality Inspector'),
  ('ap-029', 'appointment', 185, 'en', 'Royal Classic — Garments Merchandiser'),
  ('ap-030', 'appointment', 165, 'en', 'Royal Classic — Floor Manager'),
  ('ap-031', 'appointment', 175, 'en', 'Royal Classic — Showroom Salesman'),
  ('ap-032', 'appointment', 185, 'en', 'Royal Classic — Civil Engineer'),
  ('ap-033', 'appointment', 165, 'en', 'Royal Classic — Electrical Engineer'),
  ('ap-034', 'appointment', 175, 'en', 'Royal Classic — Mechanical Engineer'),
  ('ap-035', 'appointment', 185, 'en', 'Royal Classic — Electrician'),
  ('ap-036', 'appointment', 165, 'en', 'Royal Classic — Plumber'),
  ('ap-037', 'appointment', 175, 'en', 'Royal Classic — Welder'),
  ('ap-038', 'appointment', 185, 'en', 'Royal Classic — Mechanic'),
  ('ap-039', 'appointment', 165, 'en', 'Royal Classic — Secondary School Teacher'),
  ('ap-040', 'appointment', 175, 'en', 'Royal Classic — Lecturer'),
  ('ap-041', 'appointment', 185, 'en', 'Royal Classic — Nurse'),
  ('ap-042', 'appointment', 165, 'en', 'Royal Classic — Pharmacist'),
  ('ap-043', 'appointment', 175, 'en', 'Royal Classic — Lab Technician'),
  ('ap-044', 'appointment', 185, 'en', 'Royal Classic — Bank Officer'),
  ('ap-045', 'appointment', 165, 'en', 'Royal Classic — Credit Officer'),
  ('ap-046', 'appointment', 175, 'en', 'Royal Classic — Insurance Agent'),
  ('ap-047', 'appointment', 185, 'en', 'Royal Classic — Field Officer'),
  ('ap-048', 'appointment', 165, 'en', 'Royal Classic — Microfinance Officer'),
  ('ap-049', 'appointment', 175, 'en', 'Royal Classic — NGO Field Worker'),
  ('ap-050', 'appointment', 185, 'en', 'Royal Classic — Real Estate Agent'),
  ('ap-051', 'appointment', 135, 'en', 'Emerald Executive — Software Engineer'),
  ('ap-052', 'appointment', 145, 'en', 'Emerald Executive — IT Support Officer'),
  ('ap-053', 'appointment', 155, 'en', 'Emerald Executive — Network Engineer'),
  ('ap-054', 'appointment', 135, 'en', 'Emerald Executive — Graphic Designer'),
  ('ap-055', 'appointment', 145, 'en', 'Emerald Executive — Digital Marketing Executive'),
  ('ap-056', 'appointment', 155, 'en', 'Emerald Executive — Sales Executive'),
  ('ap-057', 'appointment', 135, 'en', 'Emerald Executive — Marketing Executive'),
  ('ap-058', 'appointment', 145, 'en', 'Emerald Executive — Medical Representative'),
  ('ap-059', 'appointment', 155, 'en', 'Emerald Executive — Accountant'),
  ('ap-060', 'appointment', 135, 'en', 'Emerald Executive — Finance Officer'),
  ('ap-061', 'appointment', 145, 'en', 'Emerald Executive — Audit Officer'),
  ('ap-062', 'appointment', 155, 'en', 'Emerald Executive — HR Officer'),
  ('ap-063', 'appointment', 135, 'en', 'Emerald Executive — Admin Officer'),
  ('ap-064', 'appointment', 145, 'en', 'Emerald Executive — Receptionist'),
  ('ap-065', 'appointment', 155, 'en', 'Emerald Executive — Customer Service Representative'),
  ('ap-066', 'appointment', 135, 'en', 'Emerald Executive — Call Center Agent'),
  ('ap-067', 'appointment', 145, 'en', 'Emerald Executive — Data Entry Operator'),
  ('ap-068', 'appointment', 155, 'en', 'Emerald Executive — Office Assistant'),
  ('ap-069', 'appointment', 135, 'en', 'Emerald Executive — Cashier'),
  ('ap-070', 'appointment', 145, 'en', 'Emerald Executive — Store Keeper'),
  ('ap-071', 'appointment', 155, 'en', 'Emerald Executive — Warehouse Manager'),
  ('ap-072', 'appointment', 135, 'en', 'Emerald Executive — Procurement Officer'),
  ('ap-073', 'appointment', 145, 'en', 'Emerald Executive — Logistics Coordinator'),
  ('ap-074', 'appointment', 155, 'en', 'Emerald Executive — Delivery Rider'),
  ('ap-075', 'appointment', 135, 'en', 'Emerald Executive — Driver'),
  ('ap-076', 'appointment', 195, 'en', 'Burgundy Formal — Security Guard'),
  ('ap-077', 'appointment', 205, 'en', 'Burgundy Formal — Production Supervisor'),
  ('ap-078', 'appointment', 185, 'en', 'Burgundy Formal — Quality Inspector'),
  ('ap-079', 'appointment', 195, 'en', 'Burgundy Formal — Garments Merchandiser'),
  ('ap-080', 'appointment', 205, 'en', 'Burgundy Formal — Floor Manager'),
  ('ap-081', 'appointment', 185, 'en', 'Burgundy Formal — Showroom Salesman'),
  ('ap-082', 'appointment', 195, 'en', 'Burgundy Formal — Civil Engineer'),
  ('ap-083', 'appointment', 205, 'en', 'Burgundy Formal — Electrical Engineer'),
  ('ap-084', 'appointment', 185, 'en', 'Burgundy Formal — Mechanical Engineer'),
  ('ap-085', 'appointment', 195, 'en', 'Burgundy Formal — Electrician'),
  ('ap-086', 'appointment', 205, 'en', 'Burgundy Formal — Plumber'),
  ('ap-087', 'appointment', 185, 'en', 'Burgundy Formal — Welder'),
  ('ap-088', 'appointment', 195, 'en', 'Burgundy Formal — Mechanic'),
  ('ap-089', 'appointment', 205, 'en', 'Burgundy Formal — Secondary School Teacher'),
  ('ap-090', 'appointment', 185, 'en', 'Burgundy Formal — Lecturer'),
  ('ap-091', 'appointment', 195, 'en', 'Burgundy Formal — Nurse'),
  ('ap-092', 'appointment', 205, 'en', 'Burgundy Formal — Pharmacist'),
  ('ap-093', 'appointment', 185, 'en', 'Burgundy Formal — Lab Technician'),
  ('ap-094', 'appointment', 195, 'en', 'Burgundy Formal — Bank Officer'),
  ('ap-095', 'appointment', 205, 'en', 'Burgundy Formal — Credit Officer'),
  ('ap-096', 'appointment', 185, 'en', 'Burgundy Formal — Insurance Agent'),
  ('ap-097', 'appointment', 195, 'en', 'Burgundy Formal — Field Officer'),
  ('ap-098', 'appointment', 205, 'en', 'Burgundy Formal — Microfinance Officer'),
  ('ap-099', 'appointment', 185, 'en', 'Burgundy Formal — NGO Field Worker'),
  ('ap-100', 'appointment', 195, 'en', 'Burgundy Formal — Real Estate Agent'),
  ('ap-101', 'appointment', 175, 'en', 'Charcoal Prestige — Software Engineer'),
  ('ap-102', 'appointment', 155, 'en', 'Charcoal Prestige — IT Support Officer'),
  ('ap-103', 'appointment', 165, 'en', 'Charcoal Prestige — Network Engineer'),
  ('ap-104', 'appointment', 175, 'en', 'Charcoal Prestige — Graphic Designer'),
  ('ap-105', 'appointment', 155, 'en', 'Charcoal Prestige — Digital Marketing Executive'),
  ('ap-106', 'appointment', 165, 'en', 'Charcoal Prestige — Sales Executive'),
  ('ap-107', 'appointment', 175, 'en', 'Charcoal Prestige — Marketing Executive'),
  ('ap-108', 'appointment', 155, 'en', 'Charcoal Prestige — Medical Representative'),
  ('ap-109', 'appointment', 165, 'en', 'Charcoal Prestige — Accountant'),
  ('ap-110', 'appointment', 175, 'en', 'Charcoal Prestige — Finance Officer'),
  ('ap-111', 'appointment', 155, 'en', 'Charcoal Prestige — Audit Officer'),
  ('ap-112', 'appointment', 165, 'en', 'Charcoal Prestige — HR Officer'),
  ('ap-113', 'appointment', 175, 'en', 'Charcoal Prestige — Admin Officer'),
  ('ap-114', 'appointment', 155, 'en', 'Charcoal Prestige — Receptionist'),
  ('ap-115', 'appointment', 165, 'en', 'Charcoal Prestige — Customer Service Representative'),
  ('ap-116', 'appointment', 175, 'en', 'Charcoal Prestige — Call Center Agent'),
  ('ap-117', 'appointment', 155, 'en', 'Charcoal Prestige — Data Entry Operator'),
  ('ap-118', 'appointment', 165, 'en', 'Charcoal Prestige — Office Assistant'),
  ('ap-119', 'appointment', 175, 'en', 'Charcoal Prestige — Cashier'),
  ('ap-120', 'appointment', 155, 'en', 'Charcoal Prestige — Store Keeper'),
  ('ap-121', 'appointment', 165, 'en', 'Charcoal Prestige — Warehouse Manager'),
  ('ap-122', 'appointment', 175, 'en', 'Charcoal Prestige — Procurement Officer'),
  ('ap-123', 'appointment', 155, 'en', 'Charcoal Prestige — Logistics Coordinator'),
  ('ap-124', 'appointment', 165, 'en', 'Charcoal Prestige — Delivery Rider'),
  ('ap-125', 'appointment', 175, 'en', 'Charcoal Prestige — Driver'),
  ('ap-126', 'appointment', 175, 'en', 'Teal Crest — Security Guard'),
  ('ap-127', 'appointment', 185, 'en', 'Teal Crest — Production Supervisor'),
  ('ap-128', 'appointment', 195, 'en', 'Teal Crest — Quality Inspector'),
  ('ap-129', 'appointment', 175, 'en', 'Teal Crest — Garments Merchandiser'),
  ('ap-130', 'appointment', 185, 'en', 'Teal Crest — Floor Manager'),
  ('ap-131', 'appointment', 195, 'en', 'Teal Crest — Showroom Salesman'),
  ('ap-132', 'appointment', 175, 'en', 'Teal Crest — Civil Engineer'),
  ('ap-133', 'appointment', 185, 'en', 'Teal Crest — Electrical Engineer'),
  ('ap-134', 'appointment', 195, 'en', 'Teal Crest — Mechanical Engineer'),
  ('ap-135', 'appointment', 175, 'en', 'Teal Crest — Electrician'),
  ('ap-136', 'appointment', 185, 'en', 'Teal Crest — Plumber'),
  ('ap-137', 'appointment', 195, 'en', 'Teal Crest — Welder'),
  ('ap-138', 'appointment', 175, 'en', 'Teal Crest — Mechanic'),
  ('ap-139', 'appointment', 185, 'en', 'Teal Crest — Secondary School Teacher'),
  ('ap-140', 'appointment', 195, 'en', 'Teal Crest — Lecturer'),
  ('ap-141', 'appointment', 175, 'en', 'Teal Crest — Nurse'),
  ('ap-142', 'appointment', 185, 'en', 'Teal Crest — Pharmacist'),
  ('ap-143', 'appointment', 195, 'en', 'Teal Crest — Lab Technician'),
  ('ap-144', 'appointment', 175, 'en', 'Teal Crest — Bank Officer'),
  ('ap-145', 'appointment', 185, 'en', 'Teal Crest — Credit Officer'),
  ('ap-146', 'appointment', 195, 'en', 'Teal Crest — Insurance Agent'),
  ('ap-147', 'appointment', 175, 'en', 'Teal Crest — Field Officer'),
  ('ap-148', 'appointment', 185, 'en', 'Teal Crest — Microfinance Officer'),
  ('ap-149', 'appointment', 195, 'en', 'Teal Crest — NGO Field Worker'),
  ('ap-150', 'appointment', 175, 'en', 'Teal Crest — Real Estate Agent'),
  ('ap-151', 'appointment', 135, 'en', 'Indigo Corporate — Software Engineer'),
  ('ap-152', 'appointment', 145, 'en', 'Indigo Corporate — IT Support Officer'),
  ('ap-153', 'appointment', 125, 'en', 'Indigo Corporate — Network Engineer'),
  ('ap-154', 'appointment', 135, 'en', 'Indigo Corporate — Graphic Designer'),
  ('ap-155', 'appointment', 145, 'en', 'Indigo Corporate — Digital Marketing Executive'),
  ('ap-156', 'appointment', 125, 'en', 'Indigo Corporate — Sales Executive'),
  ('ap-157', 'appointment', 135, 'en', 'Indigo Corporate — Marketing Executive'),
  ('ap-158', 'appointment', 145, 'en', 'Indigo Corporate — Medical Representative'),
  ('ap-159', 'appointment', 125, 'en', 'Indigo Corporate — Accountant'),
  ('ap-160', 'appointment', 135, 'en', 'Indigo Corporate — Finance Officer'),
  ('ap-161', 'appointment', 145, 'en', 'Indigo Corporate — Audit Officer'),
  ('ap-162', 'appointment', 125, 'en', 'Indigo Corporate — HR Officer'),
  ('ap-163', 'appointment', 135, 'en', 'Indigo Corporate — Admin Officer'),
  ('ap-164', 'appointment', 145, 'en', 'Indigo Corporate — Receptionist'),
  ('ap-165', 'appointment', 125, 'en', 'Indigo Corporate — Customer Service Representative'),
  ('ap-166', 'appointment', 135, 'en', 'Indigo Corporate — Call Center Agent'),
  ('ap-167', 'appointment', 145, 'en', 'Indigo Corporate — Data Entry Operator'),
  ('ap-168', 'appointment', 125, 'en', 'Indigo Corporate — Office Assistant'),
  ('ap-169', 'appointment', 135, 'en', 'Indigo Corporate — Cashier'),
  ('ap-170', 'appointment', 145, 'en', 'Indigo Corporate — Store Keeper'),
  ('ap-171', 'appointment', 125, 'en', 'Indigo Corporate — Warehouse Manager'),
  ('ap-172', 'appointment', 135, 'en', 'Indigo Corporate — Procurement Officer'),
  ('ap-173', 'appointment', 145, 'en', 'Indigo Corporate — Logistics Coordinator'),
  ('ap-174', 'appointment', 125, 'en', 'Indigo Corporate — Delivery Rider'),
  ('ap-175', 'appointment', 135, 'en', 'Indigo Corporate — Driver'),
  ('ap-176', 'appointment', 235, 'en', 'Gold Executive — Security Guard'),
  ('ap-177', 'appointment', 215, 'en', 'Gold Executive — Production Supervisor'),
  ('ap-178', 'appointment', 225, 'en', 'Gold Executive — Quality Inspector'),
  ('ap-179', 'appointment', 235, 'en', 'Gold Executive — Garments Merchandiser'),
  ('ap-180', 'appointment', 215, 'en', 'Gold Executive — Floor Manager'),
  ('ap-181', 'appointment', 225, 'en', 'Gold Executive — Showroom Salesman'),
  ('ap-182', 'appointment', 235, 'en', 'Gold Executive — Civil Engineer'),
  ('ap-183', 'appointment', 215, 'en', 'Gold Executive — Electrical Engineer'),
  ('ap-184', 'appointment', 225, 'en', 'Gold Executive — Mechanical Engineer'),
  ('ap-185', 'appointment', 235, 'en', 'Gold Executive — Electrician'),
  ('ap-186', 'appointment', 215, 'en', 'Gold Executive — Plumber'),
  ('ap-187', 'appointment', 225, 'en', 'Gold Executive — Welder'),
  ('ap-188', 'appointment', 235, 'en', 'Gold Executive — Mechanic'),
  ('ap-189', 'appointment', 215, 'en', 'Gold Executive — Secondary School Teacher'),
  ('ap-190', 'appointment', 225, 'en', 'Gold Executive — Lecturer'),
  ('ap-191', 'appointment', 235, 'en', 'Gold Executive — Nurse'),
  ('ap-192', 'appointment', 215, 'en', 'Gold Executive — Pharmacist'),
  ('ap-193', 'appointment', 225, 'en', 'Gold Executive — Lab Technician'),
  ('ap-194', 'appointment', 235, 'en', 'Gold Executive — Bank Officer'),
  ('ap-195', 'appointment', 215, 'en', 'Gold Executive — Credit Officer'),
  ('ap-196', 'appointment', 225, 'en', 'Gold Executive — Insurance Agent'),
  ('ap-197', 'appointment', 235, 'en', 'Gold Executive — Field Officer'),
  ('ap-198', 'appointment', 215, 'en', 'Gold Executive — Microfinance Officer'),
  ('ap-199', 'appointment', 225, 'en', 'Gold Executive — NGO Field Worker'),
  ('ap-200', 'appointment', 235, 'en', 'Gold Executive — Real Estate Agent'),
  ('ap-201', 'appointment', 195, 'en', 'Maroon Monogram — Software Engineer'),
  ('ap-202', 'appointment', 205, 'en', 'Maroon Monogram — IT Support Officer'),
  ('ap-203', 'appointment', 215, 'en', 'Maroon Monogram — Network Engineer'),
  ('ap-204', 'appointment', 195, 'en', 'Maroon Monogram — Graphic Designer'),
  ('ap-205', 'appointment', 205, 'en', 'Maroon Monogram — Digital Marketing Executive'),
  ('ap-206', 'appointment', 215, 'en', 'Maroon Monogram — Sales Executive'),
  ('ap-207', 'appointment', 195, 'en', 'Maroon Monogram — Marketing Executive'),
  ('ap-208', 'appointment', 205, 'en', 'Maroon Monogram — Medical Representative'),
  ('ap-209', 'appointment', 215, 'en', 'Maroon Monogram — Accountant'),
  ('ap-210', 'appointment', 195, 'en', 'Maroon Monogram — Finance Officer'),
  ('ap-211', 'appointment', 205, 'en', 'Maroon Monogram — Audit Officer'),
  ('ap-212', 'appointment', 215, 'en', 'Maroon Monogram — HR Officer'),
  ('ap-213', 'appointment', 195, 'en', 'Maroon Monogram — Admin Officer'),
  ('ap-214', 'appointment', 205, 'en', 'Maroon Monogram — Receptionist'),
  ('ap-215', 'appointment', 215, 'en', 'Maroon Monogram — Customer Service Representative'),
  ('ap-216', 'appointment', 195, 'en', 'Maroon Monogram — Call Center Agent'),
  ('ap-217', 'appointment', 205, 'en', 'Maroon Monogram — Data Entry Operator'),
  ('ap-218', 'appointment', 215, 'en', 'Maroon Monogram — Office Assistant'),
  ('ap-219', 'appointment', 195, 'en', 'Maroon Monogram — Cashier'),
  ('ap-220', 'appointment', 205, 'en', 'Maroon Monogram — Store Keeper'),
  ('ap-221', 'appointment', 215, 'en', 'Maroon Monogram — Warehouse Manager'),
  ('ap-222', 'appointment', 195, 'en', 'Maroon Monogram — Procurement Officer'),
  ('ap-223', 'appointment', 205, 'en', 'Maroon Monogram — Logistics Coordinator'),
  ('ap-224', 'appointment', 215, 'en', 'Maroon Monogram — Delivery Rider'),
  ('ap-225', 'appointment', 195, 'en', 'Maroon Monogram — Driver'),
  ('ap-226', 'appointment', 125, 'en', 'Slate Signature — Security Guard'),
  ('ap-227', 'appointment', 135, 'en', 'Slate Signature — Production Supervisor'),
  ('ap-228', 'appointment', 115, 'en', 'Slate Signature — Quality Inspector'),
  ('ap-229', 'appointment', 125, 'en', 'Slate Signature — Garments Merchandiser'),
  ('ap-230', 'appointment', 135, 'en', 'Slate Signature — Floor Manager'),
  ('ap-231', 'appointment', 115, 'en', 'Slate Signature — Showroom Salesman'),
  ('ap-232', 'appointment', 125, 'en', 'Slate Signature — Civil Engineer'),
  ('ap-233', 'appointment', 135, 'en', 'Slate Signature — Electrical Engineer'),
  ('ap-234', 'appointment', 115, 'en', 'Slate Signature — Mechanical Engineer'),
  ('ap-235', 'appointment', 125, 'en', 'Slate Signature — Electrician'),
  ('ap-236', 'appointment', 135, 'en', 'Slate Signature — Plumber'),
  ('ap-237', 'appointment', 115, 'en', 'Slate Signature — Welder'),
  ('ap-238', 'appointment', 125, 'en', 'Slate Signature — Mechanic'),
  ('ap-239', 'appointment', 135, 'en', 'Slate Signature — Secondary School Teacher'),
  ('ap-240', 'appointment', 115, 'en', 'Slate Signature — Lecturer'),
  ('ap-241', 'appointment', 125, 'en', 'Slate Signature — Nurse'),
  ('ap-242', 'appointment', 135, 'en', 'Slate Signature — Pharmacist'),
  ('ap-243', 'appointment', 115, 'en', 'Slate Signature — Lab Technician'),
  ('ap-244', 'appointment', 125, 'en', 'Slate Signature — Bank Officer'),
  ('ap-245', 'appointment', 135, 'en', 'Slate Signature — Credit Officer'),
  ('ap-246', 'appointment', 115, 'en', 'Slate Signature — Insurance Agent'),
  ('ap-247', 'appointment', 125, 'en', 'Slate Signature — Field Officer'),
  ('ap-248', 'appointment', 135, 'en', 'Slate Signature — Microfinance Officer'),
  ('ap-249', 'appointment', 115, 'en', 'Slate Signature — NGO Field Worker'),
  ('ap-250', 'appointment', 125, 'en', 'Slate Signature — Real Estate Agent'),
  ('ap-251', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('ap-252', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — আইটি সাপোর্ট অফিসার'),
  ('ap-253', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('ap-254', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — গ্রাফিক ডিজাইনার'),
  ('ap-255', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('ap-256', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — সেলস এক্সিকিউটিভ'),
  ('ap-257', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — মার্কেটিং এক্সিকিউটিভ'),
  ('ap-258', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('ap-259', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — হিসাবরক্ষক'),
  ('ap-260', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — ফিন্যান্স অফিসার'),
  ('ap-261', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — অডিট অফিসার'),
  ('ap-262', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — এইচআর অফিসার'),
  ('ap-263', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — অ্যাডমিন অফিসার'),
  ('ap-264', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — রিসেপশনিস্ট'),
  ('ap-265', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('ap-266', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — কল সেন্টার এজেন্ট'),
  ('ap-267', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — ডাটা এন্ট্রি অপারেটর'),
  ('ap-268', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — অফিস অ্যাসিস্ট্যান্ট'),
  ('ap-269', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — ক্যাশিয়ার'),
  ('ap-270', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — স্টোর কিপার'),
  ('ap-271', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — ওয়্যারহাউস ম্যানেজার'),
  ('ap-272', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — প্রকিউরমেন্ট অফিসার'),
  ('ap-273', 'appointment', 145, 'bn', 'নেভি ক্রেস্ট — লজিস্টিকস কোঅর্ডিনেটর'),
  ('ap-274', 'appointment', 155, 'bn', 'নেভি ক্রেস্ট — ডেলিভারি রাইডার'),
  ('ap-275', 'appointment', 165, 'bn', 'নেভি ক্রেস্ট — ড্রাইভার'),
  ('ap-276', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — সিকিউরিটি গার্ড'),
  ('ap-277', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — প্রোডাকশন সুপারভাইজার'),
  ('ap-278', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — কোয়ালিটি ইন্সপেক্টর'),
  ('ap-279', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — গার্মেন্টস মার্চেন্ডাইজার'),
  ('ap-280', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — ফ্লোর ম্যানেজার'),
  ('ap-281', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — শোরুম সেলসম্যান'),
  ('ap-282', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — সিভিল ইঞ্জিনিয়ার'),
  ('ap-283', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('ap-284', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('ap-285', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — ইলেকট্রিশিয়ান'),
  ('ap-286', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — প্লাম্বার'),
  ('ap-287', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — ওয়েল্ডার'),
  ('ap-288', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — মেকানিক'),
  ('ap-289', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — মাধ্যমিক স্কুল শিক্ষক'),
  ('ap-290', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — প্রভাষক'),
  ('ap-291', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — নার্স'),
  ('ap-292', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — ফার্মাসিস্ট'),
  ('ap-293', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — ল্যাব টেকনিশিয়ান'),
  ('ap-294', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — ব্যাংক অফিসার'),
  ('ap-295', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — ক্রেডিট অফিসার'),
  ('ap-296', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — ইন্স্যুরেন্স এজেন্ট'),
  ('ap-297', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — ফিল্ড অফিসার'),
  ('ap-298', 'appointment', 175, 'bn', 'রয়্যাল ক্লাসিক — মাইক্রোফাইন্যান্স অফিসার'),
  ('ap-299', 'appointment', 185, 'bn', 'রয়্যাল ক্লাসিক — এনজিও ফিল্ড ওয়ার্কার'),
  ('ap-300', 'appointment', 165, 'bn', 'রয়্যাল ক্লাসিক — রিয়েল এস্টেট এজেন্ট'),
  ('ap-301', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('ap-302', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — আইটি সাপোর্ট অফিসার'),
  ('ap-303', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('ap-304', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — গ্রাফিক ডিজাইনার'),
  ('ap-305', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('ap-306', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — সেলস এক্সিকিউটিভ'),
  ('ap-307', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — মার্কেটিং এক্সিকিউটিভ'),
  ('ap-308', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('ap-309', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — হিসাবরক্ষক'),
  ('ap-310', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — ফিন্যান্স অফিসার'),
  ('ap-311', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — অডিট অফিসার'),
  ('ap-312', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — এইচআর অফিসার'),
  ('ap-313', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — অ্যাডমিন অফিসার'),
  ('ap-314', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — রিসেপশনিস্ট'),
  ('ap-315', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('ap-316', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — কল সেন্টার এজেন্ট'),
  ('ap-317', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — ডাটা এন্ট্রি অপারেটর'),
  ('ap-318', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — অফিস অ্যাসিস্ট্যান্ট'),
  ('ap-319', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — ক্যাশিয়ার'),
  ('ap-320', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — স্টোর কিপার'),
  ('ap-321', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — ওয়্যারহাউস ম্যানেজার'),
  ('ap-322', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — প্রকিউরমেন্ট অফিসার'),
  ('ap-323', 'appointment', 155, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — লজিস্টিকস কোঅর্ডিনেটর'),
  ('ap-324', 'appointment', 135, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — ডেলিভারি রাইডার'),
  ('ap-325', 'appointment', 145, 'bn', 'এমেরাল্ড এক্সিকিউটিভ — ড্রাইভার'),
  ('ap-326', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — সিকিউরিটি গার্ড'),
  ('ap-327', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — প্রোডাকশন সুপারভাইজার'),
  ('ap-328', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — কোয়ালিটি ইন্সপেক্টর'),
  ('ap-329', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — গার্মেন্টস মার্চেন্ডাইজার'),
  ('ap-330', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — ফ্লোর ম্যানেজার'),
  ('ap-331', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — শোরুম সেলসম্যান'),
  ('ap-332', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — সিভিল ইঞ্জিনিয়ার'),
  ('ap-333', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('ap-334', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('ap-335', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — ইলেকট্রিশিয়ান'),
  ('ap-336', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — প্লাম্বার'),
  ('ap-337', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — ওয়েল্ডার'),
  ('ap-338', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — মেকানিক'),
  ('ap-339', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — মাধ্যমিক স্কুল শিক্ষক'),
  ('ap-340', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — প্রভাষক'),
  ('ap-341', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — নার্স'),
  ('ap-342', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — ফার্মাসিস্ট'),
  ('ap-343', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — ল্যাব টেকনিশিয়ান'),
  ('ap-344', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — ব্যাংক অফিসার'),
  ('ap-345', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — ক্রেডিট অফিসার'),
  ('ap-346', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — ইন্স্যুরেন্স এজেন্ট'),
  ('ap-347', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — ফিল্ড অফিসার'),
  ('ap-348', 'appointment', 185, 'bn', 'বারগান্ডি ফরমাল — মাইক্রোফাইন্যান্স অফিসার'),
  ('ap-349', 'appointment', 195, 'bn', 'বারগান্ডি ফরমাল — এনজিও ফিল্ড ওয়ার্কার'),
  ('ap-350', 'appointment', 205, 'bn', 'বারগান্ডি ফরমাল — রিয়েল এস্টেট এজেন্ট'),
  ('ap-351', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('ap-352', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — আইটি সাপোর্ট অফিসার'),
  ('ap-353', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('ap-354', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — গ্রাফিক ডিজাইনার'),
  ('ap-355', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('ap-356', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — সেলস এক্সিকিউটিভ'),
  ('ap-357', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — মার্কেটিং এক্সিকিউটিভ'),
  ('ap-358', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('ap-359', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — হিসাবরক্ষক'),
  ('ap-360', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — ফিন্যান্স অফিসার'),
  ('ap-361', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — অডিট অফিসার'),
  ('ap-362', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — এইচআর অফিসার'),
  ('ap-363', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — অ্যাডমিন অফিসার'),
  ('ap-364', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — রিসেপশনিস্ট'),
  ('ap-365', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('ap-366', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — কল সেন্টার এজেন্ট'),
  ('ap-367', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — ডাটা এন্ট্রি অপারেটর'),
  ('ap-368', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — অফিস অ্যাসিস্ট্যান্ট'),
  ('ap-369', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — ক্যাশিয়ার'),
  ('ap-370', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — স্টোর কিপার'),
  ('ap-371', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — ওয়্যারহাউস ম্যানেজার'),
  ('ap-372', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — প্রকিউরমেন্ট অফিসার'),
  ('ap-373', 'appointment', 165, 'bn', 'চারকোল প্রেস্টিজ — লজিস্টিকস কোঅর্ডিনেটর'),
  ('ap-374', 'appointment', 175, 'bn', 'চারকোল প্রেস্টিজ — ডেলিভারি রাইডার'),
  ('ap-375', 'appointment', 155, 'bn', 'চারকোল প্রেস্টিজ — ড্রাইভার'),
  ('ap-376', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — সিকিউরিটি গার্ড'),
  ('ap-377', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — প্রোডাকশন সুপারভাইজার'),
  ('ap-378', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — কোয়ালিটি ইন্সপেক্টর'),
  ('ap-379', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — গার্মেন্টস মার্চেন্ডাইজার'),
  ('ap-380', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — ফ্লোর ম্যানেজার'),
  ('ap-381', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — শোরুম সেলসম্যান'),
  ('ap-382', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — সিভিল ইঞ্জিনিয়ার'),
  ('ap-383', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('ap-384', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('ap-385', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — ইলেকট্রিশিয়ান'),
  ('ap-386', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — প্লাম্বার'),
  ('ap-387', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — ওয়েল্ডার'),
  ('ap-388', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — মেকানিক'),
  ('ap-389', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — মাধ্যমিক স্কুল শিক্ষক'),
  ('ap-390', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — প্রভাষক'),
  ('ap-391', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — নার্স'),
  ('ap-392', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — ফার্মাসিস্ট'),
  ('ap-393', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — ল্যাব টেকনিশিয়ান'),
  ('ap-394', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — ব্যাংক অফিসার'),
  ('ap-395', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — ক্রেডিট অফিসার'),
  ('ap-396', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — ইন্স্যুরেন্স এজেন্ট'),
  ('ap-397', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — ফিল্ড অফিসার'),
  ('ap-398', 'appointment', 195, 'bn', 'টিল ক্রেস্ট — মাইক্রোফাইন্যান্স অফিসার'),
  ('ap-399', 'appointment', 175, 'bn', 'টিল ক্রেস্ট — এনজিও ফিল্ড ওয়ার্কার'),
  ('ap-400', 'appointment', 185, 'bn', 'টিল ক্রেস্ট — রিয়েল এস্টেট এজেন্ট'),
  ('ap-401', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('ap-402', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — আইটি সাপোর্ট অফিসার'),
  ('ap-403', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('ap-404', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — গ্রাফিক ডিজাইনার'),
  ('ap-405', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('ap-406', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — সেলস এক্সিকিউটিভ'),
  ('ap-407', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — মার্কেটিং এক্সিকিউটিভ'),
  ('ap-408', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('ap-409', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — হিসাবরক্ষক'),
  ('ap-410', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — ফিন্যান্স অফিসার'),
  ('ap-411', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — অডিট অফিসার'),
  ('ap-412', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — এইচআর অফিসার'),
  ('ap-413', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — অ্যাডমিন অফিসার'),
  ('ap-414', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — রিসেপশনিস্ট'),
  ('ap-415', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('ap-416', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — কল সেন্টার এজেন্ট'),
  ('ap-417', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — ডাটা এন্ট্রি অপারেটর'),
  ('ap-418', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — অফিস অ্যাসিস্ট্যান্ট'),
  ('ap-419', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — ক্যাশিয়ার'),
  ('ap-420', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — স্টোর কিপার'),
  ('ap-421', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — ওয়্যারহাউস ম্যানেজার'),
  ('ap-422', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — প্রকিউরমেন্ট অফিসার'),
  ('ap-423', 'appointment', 125, 'bn', 'ইন্ডিগো কর্পোরেট — লজিস্টিকস কোঅর্ডিনেটর'),
  ('ap-424', 'appointment', 135, 'bn', 'ইন্ডিগো কর্পোরেট — ডেলিভারি রাইডার'),
  ('ap-425', 'appointment', 145, 'bn', 'ইন্ডিগো কর্পোরেট — ড্রাইভার'),
  ('ap-426', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — সিকিউরিটি গার্ড'),
  ('ap-427', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — প্রোডাকশন সুপারভাইজার'),
  ('ap-428', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — কোয়ালিটি ইন্সপেক্টর'),
  ('ap-429', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — গার্মেন্টস মার্চেন্ডাইজার'),
  ('ap-430', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — ফ্লোর ম্যানেজার'),
  ('ap-431', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — শোরুম সেলসম্যান'),
  ('ap-432', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — সিভিল ইঞ্জিনিয়ার'),
  ('ap-433', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('ap-434', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('ap-435', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — ইলেকট্রিশিয়ান'),
  ('ap-436', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — প্লাম্বার'),
  ('ap-437', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — ওয়েল্ডার'),
  ('ap-438', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — মেকানিক'),
  ('ap-439', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — মাধ্যমিক স্কুল শিক্ষক'),
  ('ap-440', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — প্রভাষক'),
  ('ap-441', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — নার্স'),
  ('ap-442', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — ফার্মাসিস্ট'),
  ('ap-443', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — ল্যাব টেকনিশিয়ান'),
  ('ap-444', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — ব্যাংক অফিসার'),
  ('ap-445', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — ক্রেডিট অফিসার'),
  ('ap-446', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — ইন্স্যুরেন্স এজেন্ট'),
  ('ap-447', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — ফিল্ড অফিসার'),
  ('ap-448', 'appointment', 225, 'bn', 'গোল্ড এক্সিকিউটিভ — মাইক্রোফাইন্যান্স অফিসার'),
  ('ap-449', 'appointment', 235, 'bn', 'গোল্ড এক্সিকিউটিভ — এনজিও ফিল্ড ওয়ার্কার'),
  ('ap-450', 'appointment', 215, 'bn', 'গোল্ড এক্সিকিউটিভ — রিয়েল এস্টেট এজেন্ট'),
  ('ap-451', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('ap-452', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — আইটি সাপোর্ট অফিসার'),
  ('ap-453', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('ap-454', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — গ্রাফিক ডিজাইনার'),
  ('ap-455', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('ap-456', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — সেলস এক্সিকিউটিভ'),
  ('ap-457', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — মার্কেটিং এক্সিকিউটিভ'),
  ('ap-458', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('ap-459', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — হিসাবরক্ষক'),
  ('ap-460', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — ফিন্যান্স অফিসার'),
  ('ap-461', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — অডিট অফিসার'),
  ('ap-462', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — এইচআর অফিসার'),
  ('ap-463', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — অ্যাডমিন অফিসার'),
  ('ap-464', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — রিসেপশনিস্ট'),
  ('ap-465', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('ap-466', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — কল সেন্টার এজেন্ট'),
  ('ap-467', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — ডাটা এন্ট্রি অপারেটর'),
  ('ap-468', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — অফিস অ্যাসিস্ট্যান্ট'),
  ('ap-469', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — ক্যাশিয়ার'),
  ('ap-470', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — স্টোর কিপার'),
  ('ap-471', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — ওয়্যারহাউস ম্যানেজার'),
  ('ap-472', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — প্রকিউরমেন্ট অফিসার'),
  ('ap-473', 'appointment', 215, 'bn', 'মেরুন মোনোগ্রাম — লজিস্টিকস কোঅর্ডিনেটর'),
  ('ap-474', 'appointment', 195, 'bn', 'মেরুন মোনোগ্রাম — ডেলিভারি রাইডার'),
  ('ap-475', 'appointment', 205, 'bn', 'মেরুন মোনোগ্রাম — ড্রাইভার'),
  ('ap-476', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — সিকিউরিটি গার্ড'),
  ('ap-477', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — প্রোডাকশন সুপারভাইজার'),
  ('ap-478', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — কোয়ালিটি ইন্সপেক্টর'),
  ('ap-479', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — গার্মেন্টস মার্চেন্ডাইজার'),
  ('ap-480', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — ফ্লোর ম্যানেজার'),
  ('ap-481', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — শোরুম সেলসম্যান'),
  ('ap-482', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — সিভিল ইঞ্জিনিয়ার'),
  ('ap-483', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('ap-484', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('ap-485', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — ইলেকট্রিশিয়ান'),
  ('ap-486', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — প্লাম্বার'),
  ('ap-487', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — ওয়েল্ডার'),
  ('ap-488', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — মেকানিক'),
  ('ap-489', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — মাধ্যমিক স্কুল শিক্ষক'),
  ('ap-490', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — প্রভাষক'),
  ('ap-491', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — নার্স'),
  ('ap-492', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — ফার্মাসিস্ট'),
  ('ap-493', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — ল্যাব টেকনিশিয়ান'),
  ('ap-494', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — ব্যাংক অফিসার'),
  ('ap-495', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — ক্রেডিট অফিসার'),
  ('ap-496', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — ইন্স্যুরেন্স এজেন্ট'),
  ('ap-497', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — ফিল্ড অফিসার'),
  ('ap-498', 'appointment', 115, 'bn', 'স্লেট সিগনেচার — মাইক্রোফাইন্যান্স অফিসার'),
  ('ap-499', 'appointment', 125, 'bn', 'স্লেট সিগনেচার — এনজিও ফিল্ড ওয়ার্কার'),
  ('ap-500', 'appointment', 135, 'bn', 'স্লেট সিগনেচার — রিয়েল এস্টেট এজেন্ট'),
  ('al-001', 'application', 20, 'en', 'Classic Formal — Software Engineer'),
  ('al-002', 'application', 20, 'en', 'Classic Formal — IT Support Officer'),
  ('al-003', 'application', 20, 'en', 'Classic Formal — Network Engineer'),
  ('al-004', 'application', 20, 'en', 'Classic Formal — Graphic Designer'),
  ('al-005', 'application', 20, 'en', 'Classic Formal — Digital Marketing Executive'),
  ('al-006', 'application', 20, 'en', 'Classic Formal — Sales Executive'),
  ('al-007', 'application', 20, 'en', 'Classic Formal — Marketing Executive'),
  ('al-008', 'application', 20, 'en', 'Classic Formal — Medical Representative'),
  ('al-009', 'application', 20, 'en', 'Classic Formal — Accountant'),
  ('al-010', 'application', 20, 'en', 'Classic Formal — Finance Officer'),
  ('al-011', 'application', 20, 'en', 'Classic Formal — Audit Officer'),
  ('al-012', 'application', 20, 'en', 'Classic Formal — HR Officer'),
  ('al-013', 'application', 20, 'en', 'Classic Formal — Admin Officer'),
  ('al-014', 'application', 20, 'en', 'Classic Formal — Receptionist'),
  ('al-015', 'application', 20, 'en', 'Classic Formal — Customer Service Representative'),
  ('al-016', 'application', 20, 'en', 'Classic Formal — Call Center Agent'),
  ('al-017', 'application', 20, 'en', 'Classic Formal — Data Entry Operator'),
  ('al-018', 'application', 20, 'en', 'Classic Formal — Office Assistant'),
  ('al-019', 'application', 20, 'en', 'Classic Formal — Cashier'),
  ('al-020', 'application', 20, 'en', 'Classic Formal — Store Keeper'),
  ('al-021', 'application', 20, 'en', 'Classic Formal — Warehouse Manager'),
  ('al-022', 'application', 20, 'en', 'Classic Formal — Procurement Officer'),
  ('al-023', 'application', 20, 'en', 'Classic Formal — Logistics Coordinator'),
  ('al-024', 'application', 20, 'en', 'Classic Formal — Delivery Rider'),
  ('al-025', 'application', 20, 'en', 'Classic Formal — Driver'),
  ('al-026', 'application', 20, 'en', 'Classic Formal — Security Guard'),
  ('al-027', 'application', 20, 'en', 'Classic Formal — Production Supervisor'),
  ('al-028', 'application', 20, 'en', 'Classic Formal — Quality Inspector'),
  ('al-029', 'application', 20, 'en', 'Classic Formal — Garments Merchandiser'),
  ('al-030', 'application', 20, 'en', 'Classic Formal — Floor Manager'),
  ('al-031', 'application', 20, 'en', 'Classic Formal — Showroom Salesman'),
  ('al-032', 'application', 20, 'en', 'Classic Formal — Civil Engineer'),
  ('al-033', 'application', 20, 'en', 'Classic Formal — Electrical Engineer'),
  ('al-034', 'application', 20, 'en', 'Classic Formal — Mechanical Engineer'),
  ('al-035', 'application', 20, 'en', 'Classic Formal — Electrician'),
  ('al-036', 'application', 20, 'en', 'Classic Formal — Plumber'),
  ('al-037', 'application', 20, 'en', 'Classic Formal — Welder'),
  ('al-038', 'application', 20, 'en', 'Classic Formal — Mechanic'),
  ('al-039', 'application', 20, 'en', 'Classic Formal — Secondary School Teacher'),
  ('al-040', 'application', 20, 'en', 'Classic Formal — Lecturer'),
  ('al-041', 'application', 20, 'en', 'Classic Formal — Nurse'),
  ('al-042', 'application', 20, 'en', 'Classic Formal — Pharmacist'),
  ('al-043', 'application', 20, 'en', 'Classic Formal — Lab Technician'),
  ('al-044', 'application', 20, 'en', 'Classic Formal — Bank Officer'),
  ('al-045', 'application', 20, 'en', 'Classic Formal — Credit Officer'),
  ('al-046', 'application', 20, 'en', 'Classic Formal — Insurance Agent'),
  ('al-047', 'application', 20, 'en', 'Classic Formal — Field Officer'),
  ('al-048', 'application', 20, 'en', 'Classic Formal — Microfinance Officer'),
  ('al-049', 'application', 20, 'en', 'Classic Formal — NGO Field Worker'),
  ('al-050', 'application', 20, 'en', 'Classic Formal — Real Estate Agent'),
  ('al-051', 'application', 20, 'en', 'Simple Straight — Software Engineer'),
  ('al-052', 'application', 20, 'en', 'Simple Straight — IT Support Officer'),
  ('al-053', 'application', 20, 'en', 'Simple Straight — Network Engineer'),
  ('al-054', 'application', 20, 'en', 'Simple Straight — Graphic Designer'),
  ('al-055', 'application', 20, 'en', 'Simple Straight — Digital Marketing Executive'),
  ('al-056', 'application', 20, 'en', 'Simple Straight — Sales Executive'),
  ('al-057', 'application', 20, 'en', 'Simple Straight — Marketing Executive'),
  ('al-058', 'application', 20, 'en', 'Simple Straight — Medical Representative'),
  ('al-059', 'application', 20, 'en', 'Simple Straight — Accountant'),
  ('al-060', 'application', 20, 'en', 'Simple Straight — Finance Officer'),
  ('al-061', 'application', 20, 'en', 'Simple Straight — Audit Officer'),
  ('al-062', 'application', 20, 'en', 'Simple Straight — HR Officer'),
  ('al-063', 'application', 20, 'en', 'Simple Straight — Admin Officer'),
  ('al-064', 'application', 20, 'en', 'Simple Straight — Receptionist'),
  ('al-065', 'application', 20, 'en', 'Simple Straight — Customer Service Representative'),
  ('al-066', 'application', 20, 'en', 'Simple Straight — Call Center Agent'),
  ('al-067', 'application', 20, 'en', 'Simple Straight — Data Entry Operator'),
  ('al-068', 'application', 20, 'en', 'Simple Straight — Office Assistant'),
  ('al-069', 'application', 20, 'en', 'Simple Straight — Cashier'),
  ('al-070', 'application', 20, 'en', 'Simple Straight — Store Keeper'),
  ('al-071', 'application', 20, 'en', 'Simple Straight — Warehouse Manager'),
  ('al-072', 'application', 20, 'en', 'Simple Straight — Procurement Officer'),
  ('al-073', 'application', 20, 'en', 'Simple Straight — Logistics Coordinator'),
  ('al-074', 'application', 20, 'en', 'Simple Straight — Delivery Rider'),
  ('al-075', 'application', 20, 'en', 'Simple Straight — Driver'),
  ('al-076', 'application', 20, 'en', 'Simple Straight — Security Guard'),
  ('al-077', 'application', 20, 'en', 'Simple Straight — Production Supervisor'),
  ('al-078', 'application', 20, 'en', 'Simple Straight — Quality Inspector'),
  ('al-079', 'application', 20, 'en', 'Simple Straight — Garments Merchandiser'),
  ('al-080', 'application', 20, 'en', 'Simple Straight — Floor Manager'),
  ('al-081', 'application', 20, 'en', 'Simple Straight — Showroom Salesman'),
  ('al-082', 'application', 20, 'en', 'Simple Straight — Civil Engineer'),
  ('al-083', 'application', 20, 'en', 'Simple Straight — Electrical Engineer'),
  ('al-084', 'application', 20, 'en', 'Simple Straight — Mechanical Engineer'),
  ('al-085', 'application', 20, 'en', 'Simple Straight — Electrician'),
  ('al-086', 'application', 20, 'en', 'Simple Straight — Plumber'),
  ('al-087', 'application', 20, 'en', 'Simple Straight — Welder'),
  ('al-088', 'application', 20, 'en', 'Simple Straight — Mechanic'),
  ('al-089', 'application', 20, 'en', 'Simple Straight — Secondary School Teacher'),
  ('al-090', 'application', 20, 'en', 'Simple Straight — Lecturer'),
  ('al-091', 'application', 20, 'en', 'Simple Straight — Nurse'),
  ('al-092', 'application', 20, 'en', 'Simple Straight — Pharmacist'),
  ('al-093', 'application', 20, 'en', 'Simple Straight — Lab Technician'),
  ('al-094', 'application', 20, 'en', 'Simple Straight — Bank Officer'),
  ('al-095', 'application', 20, 'en', 'Simple Straight — Credit Officer'),
  ('al-096', 'application', 20, 'en', 'Simple Straight — Insurance Agent'),
  ('al-097', 'application', 20, 'en', 'Simple Straight — Field Officer'),
  ('al-098', 'application', 20, 'en', 'Simple Straight — Microfinance Officer'),
  ('al-099', 'application', 20, 'en', 'Simple Straight — NGO Field Worker'),
  ('al-100', 'application', 20, 'en', 'Simple Straight — Real Estate Agent'),
  ('al-101', 'application', 20, 'en', 'BD Standard — Software Engineer'),
  ('al-102', 'application', 20, 'en', 'BD Standard — IT Support Officer'),
  ('al-103', 'application', 20, 'en', 'BD Standard — Network Engineer'),
  ('al-104', 'application', 20, 'en', 'BD Standard — Graphic Designer'),
  ('al-105', 'application', 20, 'en', 'BD Standard — Digital Marketing Executive'),
  ('al-106', 'application', 20, 'en', 'BD Standard — Sales Executive'),
  ('al-107', 'application', 20, 'en', 'BD Standard — Marketing Executive'),
  ('al-108', 'application', 20, 'en', 'BD Standard — Medical Representative'),
  ('al-109', 'application', 20, 'en', 'BD Standard — Accountant'),
  ('al-110', 'application', 20, 'en', 'BD Standard — Finance Officer'),
  ('al-111', 'application', 20, 'en', 'BD Standard — Audit Officer'),
  ('al-112', 'application', 20, 'en', 'BD Standard — HR Officer'),
  ('al-113', 'application', 20, 'en', 'BD Standard — Admin Officer'),
  ('al-114', 'application', 20, 'en', 'BD Standard — Receptionist'),
  ('al-115', 'application', 20, 'en', 'BD Standard — Customer Service Representative'),
  ('al-116', 'application', 20, 'en', 'BD Standard — Call Center Agent'),
  ('al-117', 'application', 20, 'en', 'BD Standard — Data Entry Operator'),
  ('al-118', 'application', 20, 'en', 'BD Standard — Office Assistant'),
  ('al-119', 'application', 20, 'en', 'BD Standard — Cashier'),
  ('al-120', 'application', 20, 'en', 'BD Standard — Store Keeper'),
  ('al-121', 'application', 20, 'en', 'BD Standard — Warehouse Manager'),
  ('al-122', 'application', 20, 'en', 'BD Standard — Procurement Officer'),
  ('al-123', 'application', 20, 'en', 'BD Standard — Logistics Coordinator'),
  ('al-124', 'application', 20, 'en', 'BD Standard — Delivery Rider'),
  ('al-125', 'application', 20, 'en', 'BD Standard — Driver'),
  ('al-126', 'application', 20, 'en', 'BD Standard — Security Guard'),
  ('al-127', 'application', 20, 'en', 'BD Standard — Production Supervisor'),
  ('al-128', 'application', 20, 'en', 'BD Standard — Quality Inspector'),
  ('al-129', 'application', 20, 'en', 'BD Standard — Garments Merchandiser'),
  ('al-130', 'application', 20, 'en', 'BD Standard — Floor Manager'),
  ('al-131', 'application', 20, 'en', 'BD Standard — Showroom Salesman'),
  ('al-132', 'application', 20, 'en', 'BD Standard — Civil Engineer'),
  ('al-133', 'application', 20, 'en', 'BD Standard — Electrical Engineer'),
  ('al-134', 'application', 20, 'en', 'BD Standard — Mechanical Engineer'),
  ('al-135', 'application', 20, 'en', 'BD Standard — Electrician'),
  ('al-136', 'application', 20, 'en', 'BD Standard — Plumber'),
  ('al-137', 'application', 20, 'en', 'BD Standard — Welder'),
  ('al-138', 'application', 20, 'en', 'BD Standard — Mechanic'),
  ('al-139', 'application', 20, 'en', 'BD Standard — Secondary School Teacher'),
  ('al-140', 'application', 20, 'en', 'BD Standard — Lecturer'),
  ('al-141', 'application', 20, 'en', 'BD Standard — Nurse'),
  ('al-142', 'application', 20, 'en', 'BD Standard — Pharmacist'),
  ('al-143', 'application', 20, 'en', 'BD Standard — Lab Technician'),
  ('al-144', 'application', 20, 'en', 'BD Standard — Bank Officer'),
  ('al-145', 'application', 20, 'en', 'BD Standard — Credit Officer'),
  ('al-146', 'application', 20, 'en', 'BD Standard — Insurance Agent'),
  ('al-147', 'application', 20, 'en', 'BD Standard — Field Officer'),
  ('al-148', 'application', 20, 'en', 'BD Standard — Microfinance Officer'),
  ('al-149', 'application', 20, 'en', 'BD Standard — NGO Field Worker'),
  ('al-150', 'application', 20, 'en', 'BD Standard — Real Estate Agent'),
  ('al-151', 'application', 20, 'en', 'Clean Simple — Software Engineer'),
  ('al-152', 'application', 20, 'en', 'Clean Simple — IT Support Officer'),
  ('al-153', 'application', 20, 'en', 'Clean Simple — Network Engineer'),
  ('al-154', 'application', 20, 'en', 'Clean Simple — Graphic Designer'),
  ('al-155', 'application', 20, 'en', 'Clean Simple — Digital Marketing Executive'),
  ('al-156', 'application', 20, 'en', 'Clean Simple — Sales Executive'),
  ('al-157', 'application', 20, 'en', 'Clean Simple — Marketing Executive'),
  ('al-158', 'application', 20, 'en', 'Clean Simple — Medical Representative'),
  ('al-159', 'application', 20, 'en', 'Clean Simple — Accountant'),
  ('al-160', 'application', 20, 'en', 'Clean Simple — Finance Officer'),
  ('al-161', 'application', 20, 'en', 'Clean Simple — Audit Officer'),
  ('al-162', 'application', 20, 'en', 'Clean Simple — HR Officer'),
  ('al-163', 'application', 20, 'en', 'Clean Simple — Admin Officer'),
  ('al-164', 'application', 20, 'en', 'Clean Simple — Receptionist'),
  ('al-165', 'application', 20, 'en', 'Clean Simple — Customer Service Representative'),
  ('al-166', 'application', 20, 'en', 'Clean Simple — Call Center Agent'),
  ('al-167', 'application', 20, 'en', 'Clean Simple — Data Entry Operator'),
  ('al-168', 'application', 20, 'en', 'Clean Simple — Office Assistant'),
  ('al-169', 'application', 20, 'en', 'Clean Simple — Cashier'),
  ('al-170', 'application', 20, 'en', 'Clean Simple — Store Keeper'),
  ('al-171', 'application', 20, 'en', 'Clean Simple — Warehouse Manager'),
  ('al-172', 'application', 20, 'en', 'Clean Simple — Procurement Officer'),
  ('al-173', 'application', 20, 'en', 'Clean Simple — Logistics Coordinator'),
  ('al-174', 'application', 20, 'en', 'Clean Simple — Delivery Rider'),
  ('al-175', 'application', 20, 'en', 'Clean Simple — Driver'),
  ('al-176', 'application', 20, 'en', 'Clean Simple — Security Guard'),
  ('al-177', 'application', 20, 'en', 'Clean Simple — Production Supervisor'),
  ('al-178', 'application', 20, 'en', 'Clean Simple — Quality Inspector'),
  ('al-179', 'application', 20, 'en', 'Clean Simple — Garments Merchandiser'),
  ('al-180', 'application', 20, 'en', 'Clean Simple — Floor Manager'),
  ('al-181', 'application', 20, 'en', 'Clean Simple — Showroom Salesman'),
  ('al-182', 'application', 20, 'en', 'Clean Simple — Civil Engineer'),
  ('al-183', 'application', 20, 'en', 'Clean Simple — Electrical Engineer'),
  ('al-184', 'application', 20, 'en', 'Clean Simple — Mechanical Engineer'),
  ('al-185', 'application', 20, 'en', 'Clean Simple — Electrician'),
  ('al-186', 'application', 20, 'en', 'Clean Simple — Plumber'),
  ('al-187', 'application', 20, 'en', 'Clean Simple — Welder'),
  ('al-188', 'application', 20, 'en', 'Clean Simple — Mechanic'),
  ('al-189', 'application', 20, 'en', 'Clean Simple — Secondary School Teacher'),
  ('al-190', 'application', 20, 'en', 'Clean Simple — Lecturer'),
  ('al-191', 'application', 20, 'en', 'Clean Simple — Nurse'),
  ('al-192', 'application', 20, 'en', 'Clean Simple — Pharmacist'),
  ('al-193', 'application', 20, 'en', 'Clean Simple — Lab Technician'),
  ('al-194', 'application', 20, 'en', 'Clean Simple — Bank Officer'),
  ('al-195', 'application', 20, 'en', 'Clean Simple — Credit Officer'),
  ('al-196', 'application', 20, 'en', 'Clean Simple — Insurance Agent'),
  ('al-197', 'application', 20, 'en', 'Clean Simple — Field Officer'),
  ('al-198', 'application', 20, 'en', 'Clean Simple — Microfinance Officer'),
  ('al-199', 'application', 20, 'en', 'Clean Simple — NGO Field Worker'),
  ('al-200', 'application', 20, 'en', 'Clean Simple — Real Estate Agent'),
  ('al-201', 'application', 20, 'en', 'Compact One Page — Software Engineer'),
  ('al-202', 'application', 20, 'en', 'Compact One Page — IT Support Officer'),
  ('al-203', 'application', 20, 'en', 'Compact One Page — Network Engineer'),
  ('al-204', 'application', 20, 'en', 'Compact One Page — Graphic Designer'),
  ('al-205', 'application', 20, 'en', 'Compact One Page — Digital Marketing Executive'),
  ('al-206', 'application', 20, 'en', 'Compact One Page — Sales Executive'),
  ('al-207', 'application', 20, 'en', 'Compact One Page — Marketing Executive'),
  ('al-208', 'application', 20, 'en', 'Compact One Page — Medical Representative'),
  ('al-209', 'application', 20, 'en', 'Compact One Page — Accountant'),
  ('al-210', 'application', 20, 'en', 'Compact One Page — Finance Officer'),
  ('al-211', 'application', 20, 'en', 'Compact One Page — Audit Officer'),
  ('al-212', 'application', 20, 'en', 'Compact One Page — HR Officer'),
  ('al-213', 'application', 20, 'en', 'Compact One Page — Admin Officer'),
  ('al-214', 'application', 20, 'en', 'Compact One Page — Receptionist'),
  ('al-215', 'application', 20, 'en', 'Compact One Page — Customer Service Representative'),
  ('al-216', 'application', 20, 'en', 'Compact One Page — Call Center Agent'),
  ('al-217', 'application', 20, 'en', 'Compact One Page — Data Entry Operator'),
  ('al-218', 'application', 20, 'en', 'Compact One Page — Office Assistant'),
  ('al-219', 'application', 20, 'en', 'Compact One Page — Cashier'),
  ('al-220', 'application', 20, 'en', 'Compact One Page — Store Keeper'),
  ('al-221', 'application', 20, 'en', 'Compact One Page — Warehouse Manager'),
  ('al-222', 'application', 20, 'en', 'Compact One Page — Procurement Officer'),
  ('al-223', 'application', 20, 'en', 'Compact One Page — Logistics Coordinator'),
  ('al-224', 'application', 20, 'en', 'Compact One Page — Delivery Rider'),
  ('al-225', 'application', 20, 'en', 'Compact One Page — Driver'),
  ('al-226', 'application', 20, 'en', 'Compact One Page — Security Guard'),
  ('al-227', 'application', 20, 'en', 'Compact One Page — Production Supervisor'),
  ('al-228', 'application', 20, 'en', 'Compact One Page — Quality Inspector'),
  ('al-229', 'application', 20, 'en', 'Compact One Page — Garments Merchandiser'),
  ('al-230', 'application', 20, 'en', 'Compact One Page — Floor Manager'),
  ('al-231', 'application', 20, 'en', 'Compact One Page — Showroom Salesman'),
  ('al-232', 'application', 20, 'en', 'Compact One Page — Civil Engineer'),
  ('al-233', 'application', 20, 'en', 'Compact One Page — Electrical Engineer'),
  ('al-234', 'application', 20, 'en', 'Compact One Page — Mechanical Engineer'),
  ('al-235', 'application', 20, 'en', 'Compact One Page — Electrician'),
  ('al-236', 'application', 20, 'en', 'Compact One Page — Plumber'),
  ('al-237', 'application', 20, 'en', 'Compact One Page — Welder'),
  ('al-238', 'application', 20, 'en', 'Compact One Page — Mechanic'),
  ('al-239', 'application', 20, 'en', 'Compact One Page — Secondary School Teacher'),
  ('al-240', 'application', 20, 'en', 'Compact One Page — Lecturer'),
  ('al-241', 'application', 20, 'en', 'Compact One Page — Nurse'),
  ('al-242', 'application', 20, 'en', 'Compact One Page — Pharmacist'),
  ('al-243', 'application', 20, 'en', 'Compact One Page — Lab Technician'),
  ('al-244', 'application', 20, 'en', 'Compact One Page — Bank Officer'),
  ('al-245', 'application', 20, 'en', 'Compact One Page — Credit Officer'),
  ('al-246', 'application', 20, 'en', 'Compact One Page — Insurance Agent'),
  ('al-247', 'application', 20, 'en', 'Compact One Page — Field Officer'),
  ('al-248', 'application', 20, 'en', 'Compact One Page — Microfinance Officer'),
  ('al-249', 'application', 20, 'en', 'Compact One Page — NGO Field Worker'),
  ('al-250', 'application', 20, 'en', 'Compact One Page — Real Estate Agent'),
  ('al-251', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('al-252', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — আইটি সাপোর্ট অফিসার'),
  ('al-253', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('al-254', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — গ্রাফিক ডিজাইনার'),
  ('al-255', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('al-256', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — সেলস এক্সিকিউটিভ'),
  ('al-257', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — মার্কেটিং এক্সিকিউটিভ'),
  ('al-258', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('al-259', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — হিসাবরক্ষক'),
  ('al-260', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ফিন্যান্স অফিসার'),
  ('al-261', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — অডিট অফিসার'),
  ('al-262', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — এইচআর অফিসার'),
  ('al-263', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — অ্যাডমিন অফিসার'),
  ('al-264', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — রিসেপশনিস্ট'),
  ('al-265', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('al-266', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — কল সেন্টার এজেন্ট'),
  ('al-267', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ডাটা এন্ট্রি অপারেটর'),
  ('al-268', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — অফিস অ্যাসিস্ট্যান্ট'),
  ('al-269', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ক্যাশিয়ার'),
  ('al-270', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — স্টোর কিপার'),
  ('al-271', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ওয়্যারহাউস ম্যানেজার'),
  ('al-272', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — প্রকিউরমেন্ট অফিসার'),
  ('al-273', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — লজিস্টিকস কোঅর্ডিনেটর'),
  ('al-274', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ডেলিভারি রাইডার'),
  ('al-275', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ড্রাইভার'),
  ('al-276', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — সিকিউরিটি গার্ড'),
  ('al-277', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — প্রোডাকশন সুপারভাইজার'),
  ('al-278', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — কোয়ালিটি ইন্সপেক্টর'),
  ('al-279', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — গার্মেন্টস মার্চেন্ডাইজার'),
  ('al-280', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ফ্লোর ম্যানেজার'),
  ('al-281', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — শোরুম সেলসম্যান'),
  ('al-282', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — সিভিল ইঞ্জিনিয়ার'),
  ('al-283', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('al-284', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('al-285', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ইলেকট্রিশিয়ান'),
  ('al-286', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — প্লাম্বার'),
  ('al-287', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ওয়েল্ডার'),
  ('al-288', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — মেকানিক'),
  ('al-289', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — মাধ্যমিক স্কুল শিক্ষক'),
  ('al-290', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — প্রভাষক'),
  ('al-291', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — নার্স'),
  ('al-292', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ফার্মাসিস্ট'),
  ('al-293', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ল্যাব টেকনিশিয়ান'),
  ('al-294', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ব্যাংক অফিসার'),
  ('al-295', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ক্রেডিট অফিসার'),
  ('al-296', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ইন্স্যুরেন্স এজেন্ট'),
  ('al-297', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — ফিল্ড অফিসার'),
  ('al-298', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — মাইক্রোফাইন্যান্স অফিসার'),
  ('al-299', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — এনজিও ফিল্ড ওয়ার্কার'),
  ('al-300', 'application', 20, 'bn', 'ক্লাসিক ফরমাল — রিয়েল এস্টেট এজেন্ট'),
  ('al-301', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('al-302', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — আইটি সাপোর্ট অফিসার'),
  ('al-303', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('al-304', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — গ্রাফিক ডিজাইনার'),
  ('al-305', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('al-306', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — সেলস এক্সিকিউটিভ'),
  ('al-307', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — মার্কেটিং এক্সিকিউটিভ'),
  ('al-308', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('al-309', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — হিসাবরক্ষক'),
  ('al-310', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ফিন্যান্স অফিসার'),
  ('al-311', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — অডিট অফিসার'),
  ('al-312', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — এইচআর অফিসার'),
  ('al-313', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — অ্যাডমিন অফিসার'),
  ('al-314', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — রিসেপশনিস্ট'),
  ('al-315', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('al-316', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — কল সেন্টার এজেন্ট'),
  ('al-317', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ডাটা এন্ট্রি অপারেটর'),
  ('al-318', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — অফিস অ্যাসিস্ট্যান্ট'),
  ('al-319', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ক্যাশিয়ার'),
  ('al-320', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — স্টোর কিপার'),
  ('al-321', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ওয়্যারহাউস ম্যানেজার'),
  ('al-322', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — প্রকিউরমেন্ট অফিসার'),
  ('al-323', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — লজিস্টিকস কোঅর্ডিনেটর'),
  ('al-324', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ডেলিভারি রাইডার'),
  ('al-325', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ড্রাইভার'),
  ('al-326', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — সিকিউরিটি গার্ড'),
  ('al-327', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — প্রোডাকশন সুপারভাইজার'),
  ('al-328', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — কোয়ালিটি ইন্সপেক্টর'),
  ('al-329', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — গার্মেন্টস মার্চেন্ডাইজার'),
  ('al-330', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ফ্লোর ম্যানেজার'),
  ('al-331', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — শোরুম সেলসম্যান'),
  ('al-332', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — সিভিল ইঞ্জিনিয়ার'),
  ('al-333', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('al-334', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('al-335', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ইলেকট্রিশিয়ান'),
  ('al-336', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — প্লাম্বার'),
  ('al-337', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ওয়েল্ডার'),
  ('al-338', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — মেকানিক'),
  ('al-339', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — মাধ্যমিক স্কুল শিক্ষক'),
  ('al-340', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — প্রভাষক'),
  ('al-341', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — নার্স'),
  ('al-342', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ফার্মাসিস্ট'),
  ('al-343', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ল্যাব টেকনিশিয়ান'),
  ('al-344', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ব্যাংক অফিসার'),
  ('al-345', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ক্রেডিট অফিসার'),
  ('al-346', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ইন্স্যুরেন্স এজেন্ট'),
  ('al-347', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — ফিল্ড অফিসার'),
  ('al-348', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — মাইক্রোফাইন্যান্স অফিসার'),
  ('al-349', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — এনজিও ফিল্ড ওয়ার্কার'),
  ('al-350', 'application', 20, 'bn', 'সিম্পল স্ট্রেইট — রিয়েল এস্টেট এজেন্ট'),
  ('al-351', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('al-352', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — আইটি সাপোর্ট অফিসার'),
  ('al-353', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('al-354', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — গ্রাফিক ডিজাইনার'),
  ('al-355', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('al-356', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — সেলস এক্সিকিউটিভ'),
  ('al-357', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — মার্কেটিং এক্সিকিউটিভ'),
  ('al-358', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('al-359', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — হিসাবরক্ষক'),
  ('al-360', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ফিন্যান্স অফিসার'),
  ('al-361', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — অডিট অফিসার'),
  ('al-362', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — এইচআর অফিসার'),
  ('al-363', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — অ্যাডমিন অফিসার'),
  ('al-364', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — রিসেপশনিস্ট'),
  ('al-365', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('al-366', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — কল সেন্টার এজেন্ট'),
  ('al-367', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ডাটা এন্ট্রি অপারেটর'),
  ('al-368', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — অফিস অ্যাসিস্ট্যান্ট'),
  ('al-369', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ক্যাশিয়ার'),
  ('al-370', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — স্টোর কিপার'),
  ('al-371', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ওয়্যারহাউস ম্যানেজার'),
  ('al-372', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — প্রকিউরমেন্ট অফিসার'),
  ('al-373', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — লজিস্টিকস কোঅর্ডিনেটর'),
  ('al-374', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ডেলিভারি রাইডার'),
  ('al-375', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ড্রাইভার'),
  ('al-376', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — সিকিউরিটি গার্ড'),
  ('al-377', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — প্রোডাকশন সুপারভাইজার'),
  ('al-378', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — কোয়ালিটি ইন্সপেক্টর'),
  ('al-379', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — গার্মেন্টস মার্চেন্ডাইজার'),
  ('al-380', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ফ্লোর ম্যানেজার'),
  ('al-381', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — শোরুম সেলসম্যান'),
  ('al-382', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — সিভিল ইঞ্জিনিয়ার'),
  ('al-383', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('al-384', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('al-385', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ইলেকট্রিশিয়ান'),
  ('al-386', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — প্লাম্বার'),
  ('al-387', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ওয়েল্ডার'),
  ('al-388', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — মেকানিক'),
  ('al-389', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — মাধ্যমিক স্কুল শিক্ষক'),
  ('al-390', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — প্রভাষক'),
  ('al-391', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — নার্স'),
  ('al-392', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ফার্মাসিস্ট'),
  ('al-393', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ল্যাব টেকনিশিয়ান'),
  ('al-394', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ব্যাংক অফিসার'),
  ('al-395', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ক্রেডিট অফিসার'),
  ('al-396', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ইন্স্যুরেন্স এজেন্ট'),
  ('al-397', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — ফিল্ড অফিসার'),
  ('al-398', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — মাইক্রোফাইন্যান্স অফিসার'),
  ('al-399', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — এনজিও ফিল্ড ওয়ার্কার'),
  ('al-400', 'application', 20, 'bn', 'বিডি স্ট্যান্ডার্ড — রিয়েল এস্টেট এজেন্ট'),
  ('al-401', 'application', 20, 'bn', 'ক্লিন সিম্পল — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('al-402', 'application', 20, 'bn', 'ক্লিন সিম্পল — আইটি সাপোর্ট অফিসার'),
  ('al-403', 'application', 20, 'bn', 'ক্লিন সিম্পল — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('al-404', 'application', 20, 'bn', 'ক্লিন সিম্পল — গ্রাফিক ডিজাইনার'),
  ('al-405', 'application', 20, 'bn', 'ক্লিন সিম্পল — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('al-406', 'application', 20, 'bn', 'ক্লিন সিম্পল — সেলস এক্সিকিউটিভ'),
  ('al-407', 'application', 20, 'bn', 'ক্লিন সিম্পল — মার্কেটিং এক্সিকিউটিভ'),
  ('al-408', 'application', 20, 'bn', 'ক্লিন সিম্পল — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('al-409', 'application', 20, 'bn', 'ক্লিন সিম্পল — হিসাবরক্ষক'),
  ('al-410', 'application', 20, 'bn', 'ক্লিন সিম্পল — ফিন্যান্স অফিসার'),
  ('al-411', 'application', 20, 'bn', 'ক্লিন সিম্পল — অডিট অফিসার'),
  ('al-412', 'application', 20, 'bn', 'ক্লিন সিম্পল — এইচআর অফিসার'),
  ('al-413', 'application', 20, 'bn', 'ক্লিন সিম্পল — অ্যাডমিন অফিসার'),
  ('al-414', 'application', 20, 'bn', 'ক্লিন সিম্পল — রিসেপশনিস্ট'),
  ('al-415', 'application', 20, 'bn', 'ক্লিন সিম্পল — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('al-416', 'application', 20, 'bn', 'ক্লিন সিম্পল — কল সেন্টার এজেন্ট'),
  ('al-417', 'application', 20, 'bn', 'ক্লিন সিম্পল — ডাটা এন্ট্রি অপারেটর'),
  ('al-418', 'application', 20, 'bn', 'ক্লিন সিম্পল — অফিস অ্যাসিস্ট্যান্ট'),
  ('al-419', 'application', 20, 'bn', 'ক্লিন সিম্পল — ক্যাশিয়ার'),
  ('al-420', 'application', 20, 'bn', 'ক্লিন সিম্পল — স্টোর কিপার'),
  ('al-421', 'application', 20, 'bn', 'ক্লিন সিম্পল — ওয়্যারহাউস ম্যানেজার'),
  ('al-422', 'application', 20, 'bn', 'ক্লিন সিম্পল — প্রকিউরমেন্ট অফিসার'),
  ('al-423', 'application', 20, 'bn', 'ক্লিন সিম্পল — লজিস্টিকস কোঅর্ডিনেটর'),
  ('al-424', 'application', 20, 'bn', 'ক্লিন সিম্পল — ডেলিভারি রাইডার'),
  ('al-425', 'application', 20, 'bn', 'ক্লিন সিম্পল — ড্রাইভার'),
  ('al-426', 'application', 20, 'bn', 'ক্লিন সিম্পল — সিকিউরিটি গার্ড'),
  ('al-427', 'application', 20, 'bn', 'ক্লিন সিম্পল — প্রোডাকশন সুপারভাইজার'),
  ('al-428', 'application', 20, 'bn', 'ক্লিন সিম্পল — কোয়ালিটি ইন্সপেক্টর'),
  ('al-429', 'application', 20, 'bn', 'ক্লিন সিম্পল — গার্মেন্টস মার্চেন্ডাইজার'),
  ('al-430', 'application', 20, 'bn', 'ক্লিন সিম্পল — ফ্লোর ম্যানেজার'),
  ('al-431', 'application', 20, 'bn', 'ক্লিন সিম্পল — শোরুম সেলসম্যান'),
  ('al-432', 'application', 20, 'bn', 'ক্লিন সিম্পল — সিভিল ইঞ্জিনিয়ার'),
  ('al-433', 'application', 20, 'bn', 'ক্লিন সিম্পল — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('al-434', 'application', 20, 'bn', 'ক্লিন সিম্পল — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('al-435', 'application', 20, 'bn', 'ক্লিন সিম্পল — ইলেকট্রিশিয়ান'),
  ('al-436', 'application', 20, 'bn', 'ক্লিন সিম্পল — প্লাম্বার'),
  ('al-437', 'application', 20, 'bn', 'ক্লিন সিম্পল — ওয়েল্ডার'),
  ('al-438', 'application', 20, 'bn', 'ক্লিন সিম্পল — মেকানিক'),
  ('al-439', 'application', 20, 'bn', 'ক্লিন সিম্পল — মাধ্যমিক স্কুল শিক্ষক'),
  ('al-440', 'application', 20, 'bn', 'ক্লিন সিম্পল — প্রভাষক'),
  ('al-441', 'application', 20, 'bn', 'ক্লিন সিম্পল — নার্স'),
  ('al-442', 'application', 20, 'bn', 'ক্লিন সিম্পল — ফার্মাসিস্ট'),
  ('al-443', 'application', 20, 'bn', 'ক্লিন সিম্পল — ল্যাব টেকনিশিয়ান'),
  ('al-444', 'application', 20, 'bn', 'ক্লিন সিম্পল — ব্যাংক অফিসার'),
  ('al-445', 'application', 20, 'bn', 'ক্লিন সিম্পল — ক্রেডিট অফিসার'),
  ('al-446', 'application', 20, 'bn', 'ক্লিন সিম্পল — ইন্স্যুরেন্স এজেন্ট'),
  ('al-447', 'application', 20, 'bn', 'ক্লিন সিম্পল — ফিল্ড অফিসার'),
  ('al-448', 'application', 20, 'bn', 'ক্লিন সিম্পল — মাইক্রোফাইন্যান্স অফিসার'),
  ('al-449', 'application', 20, 'bn', 'ক্লিন সিম্পল — এনজিও ফিল্ড ওয়ার্কার'),
  ('al-450', 'application', 20, 'bn', 'ক্লিন সিম্পল — রিয়েল এস্টেট এজেন্ট'),
  ('al-451', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — সফটওয়্যার ইঞ্জিনিয়ার'),
  ('al-452', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — আইটি সাপোর্ট অফিসার'),
  ('al-453', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — নেটওয়ার্ক ইঞ্জিনিয়ার'),
  ('al-454', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — গ্রাফিক ডিজাইনার'),
  ('al-455', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ডিজিটাল মার্কেটিং এক্সিকিউটিভ'),
  ('al-456', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — সেলস এক্সিকিউটিভ'),
  ('al-457', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — মার্কেটিং এক্সিকিউটিভ'),
  ('al-458', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — মেডিকেল রিপ্রেজেন্টেটিভ'),
  ('al-459', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — হিসাবরক্ষক'),
  ('al-460', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ফিন্যান্স অফিসার'),
  ('al-461', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — অডিট অফিসার'),
  ('al-462', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — এইচআর অফিসার'),
  ('al-463', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — অ্যাডমিন অফিসার'),
  ('al-464', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — রিসেপশনিস্ট'),
  ('al-465', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — কাস্টমার সার্ভিস রিপ্রেজেন্টেটিভ'),
  ('al-466', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — কল সেন্টার এজেন্ট'),
  ('al-467', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ডাটা এন্ট্রি অপারেটর'),
  ('al-468', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — অফিস অ্যাসিস্ট্যান্ট'),
  ('al-469', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ক্যাশিয়ার'),
  ('al-470', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — স্টোর কিপার'),
  ('al-471', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ওয়্যারহাউস ম্যানেজার'),
  ('al-472', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — প্রকিউরমেন্ট অফিসার'),
  ('al-473', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — লজিস্টিকস কোঅর্ডিনেটর'),
  ('al-474', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ডেলিভারি রাইডার'),
  ('al-475', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ড্রাইভার'),
  ('al-476', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — সিকিউরিটি গার্ড'),
  ('al-477', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — প্রোডাকশন সুপারভাইজার'),
  ('al-478', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — কোয়ালিটি ইন্সপেক্টর'),
  ('al-479', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — গার্মেন্টস মার্চেন্ডাইজার'),
  ('al-480', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ফ্লোর ম্যানেজার'),
  ('al-481', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — শোরুম সেলসম্যান'),
  ('al-482', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — সিভিল ইঞ্জিনিয়ার'),
  ('al-483', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ইলেকট্রিক্যাল ইঞ্জিনিয়ার'),
  ('al-484', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — মেকানিক্যাল ইঞ্জিনিয়ার'),
  ('al-485', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ইলেকট্রিশিয়ান'),
  ('al-486', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — প্লাম্বার'),
  ('al-487', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ওয়েল্ডার'),
  ('al-488', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — মেকানিক'),
  ('al-489', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — মাধ্যমিক স্কুল শিক্ষক'),
  ('al-490', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — প্রভাষক'),
  ('al-491', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — নার্স'),
  ('al-492', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ফার্মাসিস্ট'),
  ('al-493', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ল্যাব টেকনিশিয়ান'),
  ('al-494', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ব্যাংক অফিসার'),
  ('al-495', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ক্রেডিট অফিসার'),
  ('al-496', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ইন্স্যুরেন্স এজেন্ট'),
  ('al-497', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — ফিল্ড অফিসার'),
  ('al-498', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — মাইক্রোফাইন্যান্স অফিসার'),
  ('al-499', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — এনজিও ফিল্ড ওয়ার্কার'),
  ('al-500', 'application', 20, 'bn', 'কম্প্যাক্ট ওয়ান পেজ — রিয়েল এস্টেট এজেন্ট')
on conflict (template_id) do update
  set kind = excluded.kind,
      price = excluded.price,
      language = excluded.language,
      name = excluded.name,
      updated_at = now();

-- Paid letter download request.
--   appointment → pending request (admin approval needed), amount = price + 5
--   application → auto-approved request, amount = 20 (no service charge)
create or replace function public.request_letter_download(
  p_resume_name text,
  p_template_name text default null,
  p_template_id text default null,
  p_bkash_trx text default null,
  p_bkash_from text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  req public.download_requests;
  tpl public.letter_prices;
  v_resume text := left(coalesce(nullif(trim(p_resume_name), ''), 'Letter'), 120);
  v_tname text := left(coalesce(nullif(trim(p_template_name), ''), ''), 80);
  v_trx text := upper(regexp_replace(coalesce(p_bkash_trx, ''), '\s+', '', 'g'));
  v_from text := left(nullif(regexp_replace(coalesce(p_bkash_from, ''), '\s+', '', 'g'), ''), 20);
  v_price int;
  v_recent int := 0;
  v_auto boolean := false;
  v_free boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  v_free := coalesce(rec.free_access, false) or public.is_admin();

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  select * into tpl from public.letter_prices where template_id = coalesce(p_template_id, '');
  if tpl.template_id is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_template');
  end if;

  -- Application letters: fixed ৳20 total and no admin approval.
  -- Appointment letters: template price + ৳5 service and admin approval.
  v_auto := (tpl.kind = 'application');
  if v_auto then
    v_price := 20;
  else
    v_price := greatest(20, least(300, tpl.price)) + 5;
  end if;

  if not v_free then
    v_free := coalesce((rec.free_items ->> case when v_auto then 'application' else 'appointment' end)::boolean, false);
  end if;

  if not v_free then
    if v_trx = '' then
      return jsonb_build_object('ok', false, 'error', 'payment_required');
    end if;
    if v_trx !~ '^[A-Z0-9]{6,30}$' then
      return jsonb_build_object('ok', false, 'error', 'invalid_trx');
    end if;

    -- Same TrxID can only be submitted once.
    if exists (select 1 from public.download_requests d where d.bkash_trx = v_trx) then
      return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
    end if;
  end if;

  -- Simple rate limit: max 6 requests per 15 minutes. Free downloads are not limited.
  if not v_free then
    select count(*) into v_recent
      from public.download_requests
     where user_id = v_uid and created_at > now() - interval '15 minutes';
    if v_recent >= 6 then
      return jsonb_build_object('ok', false, 'error', 'rate_limited');
    end if;
  end if;

  if v_free then
    v_price := 0;
  end if;

  begin
    if v_free then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, 0, nullif(v_trx, ''), v_from,
         'approved', 'Free access granted by admin', now(), 'admin-free')
      returning * into req;
    elseif v_auto then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, v_price, v_trx, v_from,
         'approved', 'Auto-approved — Application Letter', now(), 'auto')
      returning * into req;
    else
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, v_price, v_trx, v_from)
      returning * into req;
    end if;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
  end;

  if v_free then
    return jsonb_build_object('ok', true, 'id', req.id, 'status', 'approved', 'reused', false,
      'amount', 0, 'price', 0, 'service', 0, 'free', true, 'auto', true);
  end if;

  return jsonb_build_object('ok', true, 'id', req.id, 'status', req.status,
    'auto', v_auto, 'amount', v_price, 'price', v_price);
end;
$$;

revoke all on function public.request_letter_download(text, text, text, text, text) from public, anon;
grant execute on function public.request_letter_download(text, text, text, text, text) to authenticated;

notify pgrst, 'reload schema';


-- ============================================================
-- PART (users table): see supabase/users.sql
-- Saves every Google / Facebook / email account into public.users.
-- ============================================================
-- ============================================================
-- CVNova — Public users table (Google / Facebook / email accounts)
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent).
--
-- What this does:
--   When a person creates an account (email + password, Google or Facebook),
--   a database trigger on auth.users fills public.users automatically.
--   It saves: email (Gmail), full name, profile photo, login method
--   (email / google / facebook), Google/Facebook account ID, signup time,
--   last sign-in time, and password_saved.
--
-- About passwords:
--   Google and Facebook never share a password with CVNova, so there is no
--   password to save for those accounts (password_saved = false).
--   For email signup, Supabase Auth already stores the password as a secure
--   one-way hash in auth.users (password_saved = true).
--   Plain-text passwords are NEVER saved here.
-- ============================================================

create table if not exists public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  avatar_url text,
  provider text not null default 'email',
  provider_id text,
  password_saved boolean not null default false,
  email_confirmed boolean not null default false,
  created_at timestamptz not null default now(),
  last_sign_in_at timestamptz,
  updated_at timestamptz not null default now()
);

comment on table public.users is
  'One row per CVNova account: email (Gmail), name, login method (email/google/facebook). Plain-text passwords are never stored.';
comment on column public.users.password_saved is
  'true = email signup; Supabase Auth stores the password as a secure hash in auth.users. false = Google/Facebook account (no password on this site).';

create index if not exists users_email_idx on public.users (lower(email));
create index if not exists users_provider_idx on public.users (provider);

-- Only the trigger below (security definer) writes to this table.
-- Read it in Supabase Dashboard -> Table Editor -> users.
alter table public.users enable row level security;
revoke all on public.users from anon, authenticated;

-- 1. Copy one auth user into public.users --------------------
create or replace function public.sync_public_user()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_provider text;
  v_provider_id text;
  v_name text;
  v_avatar text;
begin
  v_provider := coalesce(nullif(new.raw_app_meta_data ->> 'provider', ''), 'email');
  v_name := coalesce(
    nullif(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.raw_user_meta_data ->> 'name', ''),
    nullif(trim(concat_ws(' ', new.raw_user_meta_data ->> 'given_name', new.raw_user_meta_data ->> 'family_name')), ''),
    ''
  );
  v_avatar := coalesce(
    nullif(new.raw_user_meta_data ->> 'avatar_url', ''),
    nullif(new.raw_user_meta_data #>> '{picture,data,url}', ''),
    nullif(new.raw_user_meta_data ->> 'picture', ''),
    ''
  );
  select i.provider_id::text into v_provider_id
    from auth.identities i
   where i.user_id = new.id and i.provider = v_provider
   limit 1;

  insert into public.users (id, email, full_name, avatar_url, provider, provider_id,
                            password_saved, email_confirmed, created_at, last_sign_in_at, updated_at)
  values (new.id, new.email::text, v_name, v_avatar, v_provider, v_provider_id,
          (new.encrypted_password is not null), (new.email_confirmed_at is not null),
          coalesce(new.created_at, now()), new.last_sign_in_at, now())
  on conflict (id) do update set
    email = excluded.email,
    full_name = coalesce(nullif(excluded.full_name, ''), public.users.full_name),
    avatar_url = coalesce(nullif(excluded.avatar_url, ''), public.users.avatar_url),
    provider = excluded.provider,
    provider_id = coalesce(excluded.provider_id, public.users.provider_id),
    password_saved = excluded.password_saved,
    email_confirmed = excluded.email_confirmed,
    last_sign_in_at = excluded.last_sign_in_at,
    updated_at = now();

  return new;
end;
$$;

revoke all on function public.sync_public_user() from public, anon, authenticated;

-- 2. Triggers: run on account create and when the account changes ---
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.sync_public_user();

drop trigger if exists on_auth_user_updated on auth.users;
create trigger on_auth_user_updated
  after update of email, raw_user_meta_data, raw_app_meta_data, last_sign_in_at, email_confirmed_at, encrypted_password on auth.users
  for each row execute function public.sync_public_user();

-- 3. Copy accounts that already exist --------------------------------
insert into public.users (id, email, full_name, avatar_url, provider, provider_id,
                          password_saved, email_confirmed, created_at, last_sign_in_at, updated_at)
select
  u.id,
  u.email::text,
  coalesce(
    nullif(u.raw_user_meta_data ->> 'full_name', ''),
    nullif(u.raw_user_meta_data ->> 'name', ''),
    nullif(trim(concat_ws(' ', u.raw_user_meta_data ->> 'given_name', u.raw_user_meta_data ->> 'family_name')), ''),
    ''
  ),
  coalesce(
    nullif(u.raw_user_meta_data ->> 'avatar_url', ''),
    nullif(u.raw_user_meta_data #>> '{picture,data,url}', ''),
    nullif(u.raw_user_meta_data ->> 'picture', ''),
    ''
  ),
  coalesce(nullif(u.raw_app_meta_data ->> 'provider', ''), 'email'),
  (select i.provider_id::text
     from auth.identities i
    where i.user_id = u.id
      and i.provider = coalesce(nullif(u.raw_app_meta_data ->> 'provider', ''), 'email')
    limit 1),
  (u.encrypted_password is not null),
  (u.email_confirmed_at is not null),
  coalesce(u.created_at, now()),
  u.last_sign_in_at,
  now()
from auth.users u
on conflict (id) do update set
  email = excluded.email,
  full_name = coalesce(nullif(excluded.full_name, ''), public.users.full_name),
  avatar_url = coalesce(nullif(excluded.avatar_url, ''), public.users.avatar_url),
  provider = excluded.provider,
  provider_id = coalesce(excluded.provider_id, public.users.provider_id),
  password_saved = excluded.password_saved,
  email_confirmed = excluded.email_confirmed,
  last_sign_in_at = excluded.last_sign_in_at,
  updated_at = now();

notify pgrst, 'reload schema';
-- ============================================================
-- CVNova — Public users table (Google / Facebook / email accounts)
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent).
--
-- What this does:
--   When a person creates an account (email + password, Google or Facebook),
--   a database trigger on auth.users fills public.users automatically.
--   It saves: email (Gmail), full name, profile photo, login method
--   (email / google / facebook), Google/Facebook account ID, signup time,
--   last sign-in time, and password_saved.
--
-- About passwords:
--   Google and Facebook never share a password with CVNova, so there is no
--   password to save for those accounts (password_saved = false).
--   For email signup, Supabase Auth already stores the password as a secure
--   one-way hash in auth.users (password_saved = true).
--   Plain-text passwords are NEVER saved here.
-- ============================================================

create table if not exists public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  avatar_url text,
  provider text not null default 'email',
  provider_id text,
  password_saved boolean not null default false,
  email_confirmed boolean not null default false,
  created_at timestamptz not null default now(),
  last_sign_in_at timestamptz,
  updated_at timestamptz not null default now()
);

comment on table public.users is
  'One row per CVNova account: email (Gmail), name, login method (email/google/facebook). Plain-text passwords are never stored.';
comment on column public.users.password_saved is
  'true = email signup; Supabase Auth stores the password as a secure hash in auth.users. false = Google/Facebook account (no password on this site).';

create index if not exists users_email_idx on public.users (lower(email));
create index if not exists users_provider_idx on public.users (provider);

-- Only the trigger below (security definer) writes to this table.
-- Read it in Supabase Dashboard -> Table Editor -> users.
alter table public.users enable row level security;
revoke all on public.users from anon, authenticated;

-- 1. Copy one auth user into public.users --------------------
create or replace function public.sync_public_user()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_provider text;
  v_provider_id text;
  v_name text;
  v_avatar text;
begin
  v_provider := coalesce(nullif(new.raw_app_meta_data ->> 'provider', ''), 'email');
  v_name := coalesce(
    nullif(new.raw_user_meta_data ->> 'full_name', ''),
    nullif(new.raw_user_meta_data ->> 'name', ''),
    nullif(trim(concat_ws(' ', new.raw_user_meta_data ->> 'given_name', new.raw_user_meta_data ->> 'family_name')), ''),
    ''
  );
  v_avatar := coalesce(
    nullif(new.raw_user_meta_data ->> 'avatar_url', ''),
    nullif(new.raw_user_meta_data #>> '{picture,data,url}', ''),
    nullif(new.raw_user_meta_data ->> 'picture', ''),
    ''
  );
  select i.provider_id::text into v_provider_id
    from auth.identities i
   where i.user_id = new.id and i.provider = v_provider
   limit 1;

  insert into public.users (id, email, full_name, avatar_url, provider, provider_id,
                            password_saved, email_confirmed, created_at, last_sign_in_at, updated_at)
  values (new.id, new.email::text, v_name, v_avatar, v_provider, v_provider_id,
          (new.encrypted_password is not null), (new.email_confirmed_at is not null),
          coalesce(new.created_at, now()), new.last_sign_in_at, now())
  on conflict (id) do update set
    email = excluded.email,
    full_name = coalesce(nullif(excluded.full_name, ''), public.users.full_name),
    avatar_url = coalesce(nullif(excluded.avatar_url, ''), public.users.avatar_url),
    provider = excluded.provider,
    provider_id = coalesce(excluded.provider_id, public.users.provider_id),
    password_saved = excluded.password_saved,
    email_confirmed = excluded.email_confirmed,
    last_sign_in_at = excluded.last_sign_in_at,
    updated_at = now();

  return new;
end;
$$;

revoke all on function public.sync_public_user() from public, anon, authenticated;

-- 2. Triggers: run on account create and when the account changes ---
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.sync_public_user();

drop trigger if exists on_auth_user_updated on auth.users;
create trigger on_auth_user_updated
  after update of email, raw_user_meta_data, raw_app_meta_data, last_sign_in_at, email_confirmed_at, encrypted_password on auth.users
  for each row execute function public.sync_public_user();

-- 3. Copy accounts that already exist --------------------------------
insert into public.users (id, email, full_name, avatar_url, provider, provider_id,
                          password_saved, email_confirmed, created_at, last_sign_in_at, updated_at)
select
  u.id,
  u.email::text,
  coalesce(
    nullif(u.raw_user_meta_data ->> 'full_name', ''),
    nullif(u.raw_user_meta_data ->> 'name', ''),
    nullif(trim(concat_ws(' ', u.raw_user_meta_data ->> 'given_name', u.raw_user_meta_data ->> 'family_name')), ''),
    ''
  ),
  coalesce(
    nullif(u.raw_user_meta_data ->> 'avatar_url', ''),
    nullif(u.raw_user_meta_data #>> '{picture,data,url}', ''),
    nullif(u.raw_user_meta_data ->> 'picture', ''),
    ''
  ),
  coalesce(nullif(u.raw_app_meta_data ->> 'provider', ''), 'email'),
  (select i.provider_id::text
     from auth.identities i
    where i.user_id = u.id
      and i.provider = coalesce(nullif(u.raw_app_meta_data ->> 'provider', ''), 'email')
    limit 1),
  (u.encrypted_password is not null),
  (u.email_confirmed_at is not null),
  coalesce(u.created_at, now()),
  u.last_sign_in_at,
  now()
from auth.users u
on conflict (id) do update set
  email = excluded.email,
  full_name = coalesce(nullif(excluded.full_name, ''), public.users.full_name),
  avatar_url = coalesce(nullif(excluded.avatar_url, ''), public.users.avatar_url),
  provider = excluded.provider,
  provider_id = coalesce(excluded.provider_id, public.users.provider_id),
  password_saved = excluded.password_saved,
  email_confirmed = excluded.email_confirmed,
  last_sign_in_at = excluded.last_sign_in_at,
  updated_at = now();

notify pgrst, 'reload schema';

-- 4. Admin panel list: every account with email, name, provider and password_saved ---
-- Needs public.is_admin() from supabase/admin-panel.sql / supabase/setup.sql.
create or replace function public.admin_list_accounts(p_limit int default 500)
returns table (
  user_id uuid,
  email text,
  full_name text,
  provider text,
  provider_id text,
  avatar_url text,
  password_saved boolean,
  email_confirmed boolean,
  created_at timestamptz,
  last_sign_in_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    u.id as user_id,
    u.email,
    u.full_name,
    u.provider,
    u.provider_id,
    u.avatar_url,
    u.password_saved,
    u.email_confirmed,
    u.created_at,
    u.last_sign_in_at
  from public.users u
  order by u.created_at desc nulls last
  limit least(coalesce(p_limit, 500), 2000);
end;
$$;

revoke all on function public.admin_list_accounts(int) from public, anon;
grant execute on function public.admin_list_accounts(int) to authenticated;

notify pgrst, 'reload schema';

-- ============================================================
-- CVNova — Admin panel: remaining features
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent). Fresh installs get it from setup.sql.
--
-- Adds:
--   • Revoke / delete download requests
--   • Delete a CV from the gallery
--   • Add / remove admins (owner emails stay admin always)
--   • Admin activity logs list
-- ============================================================

-- 1. Requests: revoke an approved (not yet downloaded) request -------

create or replace function public.admin_revoke_request(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  req public.download_requests;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  update public.download_requests r
     set status = 'rejected',
         admin_note = coalesce(nullif(left(trim(coalesce(r.admin_note, '')), 300), ''), 'Revoked by admin'),
         decided_at = now(),
         decided_by = v_admin
   where r.id = p_id and r.status = 'approved' and r.used_at is null
  returning * into req;

  if req.id is null then
    if exists (select 1 from public.download_requests d where d.id = p_id and d.status = 'approved' and d.used_at is not null) then
      raise exception 'Request was already downloaded and cannot be revoked';
    end if;
    raise exception 'Request not found or not approved';
  end if;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'revoke_request', req.user_id, req.email,
          jsonb_build_object('request_id', req.id, 'resume_name', req.resume_name));

  return jsonb_build_object('ok', true, 'id', req.id, 'status', 'rejected');
end;
$$;

-- 2. Requests: delete one request ------------------------------------

create or replace function public.admin_delete_request(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  req public.download_requests;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  delete from public.download_requests d where d.id = p_id returning * into req;
  if req.id is null then
    raise exception 'Request not found';
  end if;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'delete_request', req.user_id, req.email,
          jsonb_build_object('request_id', req.id, 'resume_name', req.resume_name, 'status', req.status));

  return jsonb_build_object('ok', true, 'id', req.id);
end;
$$;

-- 3. Gallery: delete one CV ------------------------------------------

create or replace function public.admin_delete_gallery_item(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  g public.cv_gallery;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  delete from public.cv_gallery c where c.id = p_id returning * into g;
  if g.id is null then
    raise exception 'CV not found';
  end if;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'delete_gallery_cv', g.user_id, g.email,
          jsonb_build_object('gallery_id', g.id, 'full_name', coalesce(g.full_name, '')));

  return jsonb_build_object('ok', true, 'id', g.id);
end;
$$;

-- 4. Admins list: owner emails + added admins -----------------------

create or replace function public.admin_list_admins()
returns table (
  email text,
  source text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select x.email, x.source, x.created_at
  from (
    select e::text as email, 'owner'::text as source, null::timestamptz as created_at
    select 'mdshihabshak62@gmail.com'::text as email, 'owner'::text as source, null::timestamptz as created_at
    union all
    select lower(a.email)::text as email, 'added'::text as source, a.created_at
    from public.admin_users a
    where lower(a.email) <> 'mdshihabshak62@gmail.com'
  ) x
  order by (x.source = 'owner') desc, x.email;
end;
$$;

-- 5. Add an admin by email -------------------------------------------

create or replace function public.admin_add_admin(p_email text)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_email text := lower(nullif(trim(coalesce(p_email, '')), ''));
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  if v_email is null or v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'Enter a valid email address';
  end if;

  if lower(v_email) = 'mdshihabshak62@gmail.com'
     or exists (select 1 from public.admin_users a where lower(a.email) = v_email) then
    return jsonb_build_object('ok', true, 'email', v_email, 'already', true);
  end if;

  insert into public.admin_users (email) values (v_email)
  on conflict (email) do nothing;

  insert into public.admin_logs (admin_email, action, target_email, details)
  values (v_admin, 'add_admin', v_email, jsonb_build_object('email', v_email));

  return jsonb_build_object('ok', true, 'email', v_email, 'already', false);
end;
$$;

-- 6. Remove an added admin (owner emails and yourself are protected) --

create or replace function public.admin_remove_admin(p_email text)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_email text := lower(nullif(trim(coalesce(p_email, '')), ''));
  v_removed text;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  if v_email is null then
    raise exception 'Enter an email address';
  end if;

  if v_email = 'mdshihabshak62@gmail.com' then
    raise exception 'Owner admin emails cannot be removed';
  end if;

  if v_email = lower(coalesce(v_admin, '')) then
    raise exception 'You cannot remove your own admin access';
  end if;

  delete from public.admin_users a where lower(a.email) = v_email returning a.email into v_removed;
  if v_removed is null then
    raise exception 'That email is not in the added admin list';
  end if;

  insert into public.admin_logs (admin_email, action, target_email, details)
  values (v_admin, 'remove_admin', v_removed, jsonb_build_object('email', v_removed));

  return jsonb_build_object('ok', true, 'email', v_removed);
end;
$$;

-- 7. Admin activity logs ---------------------------------------------

create or replace function public.admin_list_logs(p_limit int default 200)
returns table (
  id bigint,
  admin_email text,
  action text,
  target_user_id uuid,
  target_email text,
  details jsonb,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    l.id,
    coalesce(l.admin_email, '')::text as admin_email,
    l.action,
    l.target_user_id,
    coalesce(l.target_email, '')::text as target_email,
    coalesce(l.details, '{}'::jsonb) as details,
    l.created_at
  from public.admin_logs l
  order by l.id desc
  limit least(coalesce(p_limit, 200), 1000);
end;
$$;

-- 8. Permissions -----------------------------------------------------

revoke all on function public.admin_revoke_request(uuid) from public, anon;
grant execute on function public.admin_revoke_request(uuid) to authenticated;
revoke all on function public.admin_delete_request(uuid) from public, anon;
grant execute on function public.admin_delete_request(uuid) to authenticated;
revoke all on function public.admin_delete_gallery_item(bigint) from public, anon;
grant execute on function public.admin_delete_gallery_item(bigint) to authenticated;
revoke all on function public.admin_list_admins() from public, anon;
grant execute on function public.admin_list_admins() to authenticated;
revoke all on function public.admin_add_admin(text) from public, anon;
grant execute on function public.admin_add_admin(text) to authenticated;
revoke all on function public.admin_remove_admin(text) from public, anon;
grant execute on function public.admin_remove_admin(text) to authenticated;
revoke all on function public.admin_list_logs(int) from public, anon;
grant execute on function public.admin_list_logs(int) to authenticated;

notify pgrst, 'reload schema';
-- ============================================================
-- CVNova — Admin Pro: visitor IP records, traffic stats (7 / 15 / 30 /
-- 60 / 365 days) and CV Gallery photo thumbnails.
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent). It is also at the end of supabase/setup.sql.
-- ============================================================

-- ---------- 1. CV Gallery: photo thumbnail column ----------

alter table public.cv_gallery add column if not exists photo_thumb text;

-- Save (or update) one CV in the gallery, now with a small thumbnail photo.
-- Old 8-argument version is replaced so the new p_photo_thumb argument works.
drop function if exists public.save_cv_gallery(text, text, text, text, text, text, jsonb, text);

create or replace function public.save_cv_gallery(
  p_visitor_id text,
  p_resume_key text,
  p_resume_name text default null,
  p_template_id text default null,
  p_template_name text default null,
  p_language text default 'en',
  p_data jsonb default null,
  p_photo text default null,
  p_photo_thumb text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_visitor text := left(regexp_replace(coalesce(p_visitor_id, ''), '[^a-zA-Z0-9_-]', '', 'g'), 64);
  v_key text := left(coalesce(nullif(trim(p_resume_key), ''), 'draft'), 80);
  v_data jsonb := coalesce(p_data, '{}'::jsonb);
  v_personal jsonb := coalesce(p_data -> 'personal', '{}'::jsonb);
  v_photo text := nullif(trim(coalesce(p_photo, '')), '');
  v_thumb text := nullif(trim(coalesce(p_photo_thumb, '')), '');
  v_row public.cv_gallery;
begin
  if length(v_visitor) < 8 then
    return jsonb_build_object('ok', false, 'error', 'invalid_visitor');
  end if;

  if jsonb_typeof(v_data) <> 'object' then
    return jsonb_build_object('ok', false, 'error', 'invalid_data');
  end if;

  if octet_length(v_data::text) > 200000 then
    return jsonb_build_object('ok', false, 'error', 'too_large');
  end if;

  if v_photo is not null then
    if length(v_photo) > 600000 or v_photo !~ '^data:image/(png|jpe?g|webp|gif);base64,' then
      v_photo := null;
    end if;
  end if;

  if v_thumb is not null then
    if length(v_thumb) > 160000 or v_thumb !~ '^data:image/(png|jpe?g|webp);base64,' then
      v_thumb := null;
    end if;
  end if;

  insert into public.cv_gallery (
    visitor_id, resume_key, user_id, full_name, job_title, email, phone, location,
    resume_name, template_id, template_name, language, photo, photo_thumb, data
  ) values (
    v_visitor, v_key, auth.uid(),
    left(coalesce(v_personal ->> 'fullName', ''), 120),
    left(coalesce(v_personal ->> 'title', ''), 120),
    left(coalesce(v_personal ->> 'email', ''), 160),
    left(coalesce(v_personal ->> 'phone', ''), 40),
    left(coalesce(v_personal ->> 'location', ''), 160),
    left(coalesce(nullif(trim(p_resume_name), ''), 'Resume'), 120),
    left(coalesce(nullif(trim(p_template_id), ''), ''), 80),
    left(coalesce(nullif(trim(p_template_name), ''), ''), 80),
    case when lower(coalesce(p_language, '')) = 'bn' then 'bn' else 'en' end,
    v_photo,
    v_thumb,
    v_data
  )
  on conflict (visitor_id, resume_key) do update set
    user_id = coalesce(excluded.user_id, public.cv_gallery.user_id),
    full_name = excluded.full_name,
    job_title = excluded.job_title,
    email = excluded.email,
    phone = excluded.phone,
    location = excluded.location,
    resume_name = excluded.resume_name,
    template_id = excluded.template_id,
    template_name = excluded.template_name,
    language = excluded.language,
    photo = coalesce(excluded.photo, public.cv_gallery.photo),
    photo_thumb = coalesce(excluded.photo_thumb, public.cv_gallery.photo_thumb),
    data = excluded.data,
    updated_at = now()
  returning * into v_row;

  delete from public.cv_gallery g
  where g.visitor_id = v_visitor
    and g.id not in (
      select k.id
      from public.cv_gallery k
      where k.visitor_id = v_visitor
      order by k.updated_at desc, k.id desc
      limit 5
    );

  return jsonb_build_object('ok', true, 'id', v_row.id);
end;
$$;

-- Admin: list of CVs in the gallery (serial = id) with a photo thumbnail.
drop function if exists public.admin_list_gallery(int);

create or replace function public.admin_list_gallery(p_limit int default 300)
returns table (
  id bigint,
  user_id uuid,
  full_name text,
  job_title text,
  email text,
  phone text,
  location text,
  resume_name text,
  template_id text,
  template_name text,
  language text,
  has_photo boolean,
  photo_thumb text,
  is_guest boolean,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    g.id,
    g.user_id,
    coalesce(g.full_name, '')::text as full_name,
    coalesce(g.job_title, '')::text as job_title,
    coalesce(g.email, '')::text as email,
    coalesce(g.phone, '')::text as phone,
    coalesce(g.location, '')::text as location,
    coalesce(g.resume_name, 'Resume')::text as resume_name,
    coalesce(g.template_id, '')::text as template_id,
    coalesce(g.template_name, '')::text as template_name,
    coalesce(g.language, 'en')::text as language,
    (g.photo is not null) as has_photo,
    coalesce(g.photo_thumb, g.photo)::text as photo_thumb,
    (g.user_id is null) as is_guest,
    g.created_at,
    g.updated_at
  from public.cv_gallery g
  order by g.id desc
  limit least(coalesce(p_limit, 300), 1000);
end;
$$;

revoke all on function public.save_cv_gallery(text, text, text, text, text, text, jsonb, text, text) from public;
grant execute on function public.save_cv_gallery(text, text, text, text, text, text, jsonb, text, text) to anon, authenticated;
revoke all on function public.admin_list_gallery(int) from public, anon;
grant execute on function public.admin_list_gallery(int) to authenticated;

-- ---------- 2. Visitor visits (IP, device, page) ----------

create table if not exists public.visitor_visits (
  id bigserial primary key,
  visitor_id text not null,
  user_id uuid references auth.users(id) on delete set null,
  email text,
  ip text,
  city text,
  region text,
  country text,
  isp text,
  page text,
  referrer text,
  user_agent text,
  created_at timestamptz not null default now()
);

create index if not exists visitor_visits_created_idx on public.visitor_visits (created_at desc);
create index if not exists visitor_visits_visitor_idx on public.visitor_visits (visitor_id, created_at desc);
create index if not exists visitor_visits_ip_idx on public.visitor_visits (ip);
create index if not exists visitor_visits_user_idx on public.visitor_visits (user_id, created_at desc);
create index if not exists visitor_visits_email_idx on public.visitor_visits (lower(email));

alter table public.visitor_visits enable row level security;
revoke all on public.visitor_visits from anon, authenticated;
revoke all on sequence public.visitor_visits_id_seq from anon, authenticated;

-- Save one page visit. Callable by guests (anon) and signed-in users.
-- The browser sends the public IP and city from a free IP lookup service
-- (see js/track.js) because the site is static. Signed-in users also store
-- their account id and email on the visit.
create or replace function public.log_visit(
  p_visitor_id text,
  p_page text default null,
  p_referrer text default null,
  p_ip text default null,
  p_city text default null,
  p_region text default null,
  p_country text default null,
  p_isp text default null,
  p_user_agent text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  c_visitor_daily constant int := 40;
  c_ip_daily constant int := 120;
  c_global_daily constant int := 3000;
  c_keep_days constant int := 365;
  v_visitor text := left(regexp_replace(coalesce(p_visitor_id, ''), '[^a-zA-Z0-9_-]', '', 'g'), 64);
  v_page text := left(coalesce(nullif(trim(p_page), ''), '/'), 160);
  v_ip text := null;
  v_uid uuid := auth.uid();
  v_email text;
  v_count int;
begin
  if length(v_visitor) < 8 then
    return jsonb_build_object('ok', false, 'error', 'invalid_visitor');
  end if;

  -- Accept only a real IP address (IPv4 or IPv6). Bad/fake text is dropped.
  begin
    if coalesce(trim(p_ip), '') <> '' then
      v_ip := host(trim(p_ip)::inet);
    end if;
  exception when others then
    v_ip := null;
  end;

  if v_uid is not null then
    select lower(u.email) into v_email from auth.users u where u.id = v_uid;
  end if;

  -- Ignore quick reloads of the same page by the same browser.
  if exists (
    select 1 from public.visitor_visits vv
    where vv.visitor_id = v_visitor
      and vv.page = v_page
      and vv.created_at > now() - interval '8 seconds'
  ) then
    return jsonb_build_object('ok', true, 'deduped', true);
  end if;

  -- Daily limits (rolling 24 hours), checked on the server.
  select count(*) into v_count
    from public.visitor_visits
   where visitor_id = v_visitor
     and created_at > now() - interval '24 hours';
  if v_count >= c_visitor_daily then
    return jsonb_build_object('ok', true, 'limited', 'visitor');
  end if;

  if v_ip is not null then
    select count(*) into v_count
      from public.visitor_visits
     where ip = v_ip
       and created_at > now() - interval '24 hours';
    if v_count >= c_ip_daily then
      return jsonb_build_object('ok', true, 'limited', 'ip');
    end if;
  end if;

  if v_ip is null then
    -- Without a valid IP, cap by browser only (already checked above) and
    -- also cap total no-IP rows so fake calls without an IP cannot flood.
    select count(*) into v_count
      from public.visitor_visits
     where ip is null
       and created_at > now() - interval '24 hours';
    if v_count >= c_visitor_daily * 5 then
      return jsonb_build_object('ok', true, 'limited', 'no_ip');
    end if;
  end if;

  select count(*) into v_count
    from public.visitor_visits
   where created_at > now() - interval '24 hours';
  if v_count >= c_global_daily then
    return jsonb_build_object('ok', true, 'limited', 'global');
  end if;

  insert into public.visitor_visits (
    visitor_id, user_id, email, ip, city, region, country, isp, page, referrer, user_agent
  ) values (
    v_visitor,
    v_uid,
    v_email,
    v_ip,
    left(coalesce(nullif(trim(p_city), ''), ''), 80),
    left(coalesce(nullif(trim(p_region), ''), ''), 80),
    left(coalesce(nullif(trim(p_country), ''), ''), 80),
    left(coalesce(nullif(trim(p_isp), ''), ''), 120),
    v_page,
    left(coalesce(nullif(trim(p_referrer), ''), ''), 300),
    left(coalesce(nullif(trim(p_user_agent), ''), ''), 300)
  );

  -- Keep only the last 365 days. Old rows are removed as new visits arrive.
  delete from public.visitor_visits where created_at < now() - (c_keep_days * interval '1 day');

  return jsonb_build_object('ok', true);
exception when others then
  return jsonb_build_object('ok', false, 'error', 'failed');
end;
$$;

create or replace function public.cleanup_visitor_visits(p_keep_days int default 365)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  v_days int := greatest(30, least(coalesce(p_keep_days, 365), 400));
  v_deleted int := 0;
begin
  delete from public.visitor_visits
   where created_at < now() - (v_days * interval '1 day');
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

-- Admin: traffic summary for the last N days (7 / 15 / 30 / 60 / 365).
create or replace function public.admin_traffic_stats(p_days int default 7)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth
as $$
declare
  v_days int := greatest(1, least(coalesce(p_days, 7), 400));
  v_start timestamptz := date_trunc('day', now()) - ((greatest(1, least(coalesce(p_days, 7), 400)) - 1) * interval '1 day');
  v_result jsonb;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'ok', true,
    'days', v_days,
    'range_start', v_start,
    'generated_at', now(),
    'total_visits', (select count(*)::int from public.visitor_visits where created_at >= v_start),
    'unique_visitors', (select count(distinct visitor_id)::int from public.visitor_visits where created_at >= v_start),
    'unique_ips', (select count(distinct ip)::int from public.visitor_visits where created_at >= v_start and ip is not null),
    'signed_in_visits', (select count(*)::int from public.visitor_visits where created_at >= v_start and user_id is not null),
    'guest_visits', (select count(*)::int from public.visitor_visits where created_at >= v_start and user_id is null),
    'today_visits', (select count(*)::int from public.visitor_visits where created_at >= date_trunc('day', now())),
    'by_day', coalesce((
      select jsonb_agg(jsonb_build_object(
        'day', d.day,
        'visits', coalesce(v.visits, 0),
        'visitors', coalesce(v.visitors, 0)
      ) order by d.day)
      from (
        select generate_series(
          date_trunc('day', now()) - ((v_days - 1) * interval '1 day'),
          date_trunc('day', now()),
          interval '1 day'
        )::date as day
      ) d
      left join (
        select created_at::date as day, count(*)::int as visits, count(distinct visitor_id)::int as visitors
        from public.visitor_visits
        where created_at >= v_start
        group by created_at::date
      ) v on v.day = d.day
    ), '[]'::jsonb),
    'top_pages', coalesce((
      select jsonb_agg(jsonb_build_object('page', page, 'visits', c) order by c desc)
      from (
        select coalesce(nullif(page, ''), '(unknown)') as page, count(*)::int as c
        from public.visitor_visits
        where created_at >= v_start
        group by coalesce(nullif(page, ''), '(unknown)')
        order by c desc
        limit 8
      ) p
    ), '[]'::jsonb),
    'top_ips', coalesce((
      select jsonb_agg(jsonb_build_object('ip', ip, 'visits', c, 'city', city, 'country', country) order by c desc)
      from (
        select ip, max(city) as city, max(country) as country, count(*)::int as c
        from public.visitor_visits
        where created_at >= v_start and ip is not null and ip <> ''
        group by ip
        order by c desc
        limit 8
      ) t
    ), '[]'::jsonb)
  ) into v_result;

  return v_result;
end;
$$;

-- Admin: recent visits in the last N days (newest first).
create or replace function public.admin_list_visits(p_days int default 7, p_limit int default 300)
returns table (
  id bigint,
  visitor_id text,
  user_id uuid,
  email text,
  ip text,
  city text,
  region text,
  country text,
  isp text,
  page text,
  referrer text,
  user_agent text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
declare
  v_days int := greatest(1, least(coalesce(p_days, 7), 400));
  v_start timestamptz := date_trunc('day', now()) - ((v_days - 1) * interval '1 day');
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    v.id,
    v.visitor_id,
    v.user_id,
    coalesce(v.email, '')::text as email,
    coalesce(v.ip, '')::text as ip,
    coalesce(v.city, '')::text as city,
    coalesce(v.region, '')::text as region,
    coalesce(v.country, '')::text as country,
    coalesce(v.isp, '')::text as isp,
    coalesce(v.page, '')::text as page,
    coalesce(v.referrer, '')::text as referrer,
    coalesce(v.user_agent, '')::text as user_agent,
    v.created_at
  from public.visitor_visits v
  where v.created_at >= v_start
  order by v.created_at desc, v.id desc
  limit least(coalesce(p_limit, 300), 2000);
end;
$$;

-- Admin: last IP and visit count for every signed-in user (keyed by user id
-- and by email so the Users, Logins and Accounts tabs can show the IP).
create or replace function public.admin_user_activity()
returns table (
  user_id uuid,
  email text,
  last_ip text,
  city text,
  region text,
  country text,
  isp text,
  visits bigint,
  last_visit_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    v.user_id,
    lower(coalesce(v.email, ''))::text as email,
    (array_agg(nullif(v.ip, '') order by v.created_at desc) filter (where nullif(v.ip, '') is not null))[1],
    (array_agg(nullif(v.city, '') order by v.created_at desc) filter (where nullif(v.city, '') is not null))[1],
    (array_agg(nullif(v.region, '') order by v.created_at desc) filter (where nullif(v.region, '') is not null))[1],
    (array_agg(nullif(v.country, '') order by v.created_at desc) filter (where nullif(v.country, '') is not null))[1],
    (array_agg(nullif(v.isp, '') order by v.created_at desc) filter (where nullif(v.isp, '') is not null))[1],
    count(*)::bigint as visits,
    max(v.created_at) as last_visit_at
  from public.visitor_visits v
  where v.user_id is not null or coalesce(v.email, '') <> ''
  group by v.user_id, lower(coalesce(v.email, ''));
end;
$$;

revoke all on function public.log_visit(text, text, text, text, text, text, text, text, text) from public;
grant execute on function public.log_visit(text, text, text, text, text, text, text, text, text) to anon, authenticated;

revoke all on function public.admin_traffic_stats(int) from public, anon;
revoke all on function public.admin_list_visits(int, int) from public, anon;
revoke all on function public.admin_user_activity() from public, anon;
grant execute on function public.admin_traffic_stats(int) to authenticated;
grant execute on function public.admin_list_visits(int, int) to authenticated;
grant execute on function public.admin_user_activity() to authenticated;

notify pgrst, 'reload schema';
-- ============================================================
-- CVNova — v2 upgrade: premium packages (7 days / 30 days / 12 months),
-- free CV download credits (1, 2, 3 or all), admin <-> Supabase sync,
-- 1,000 new CV template prices.
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent). Everything the admin panel changes is
-- stored in Supabase tables, so the admin panel and the Supabase dashboard
-- always show the same data.
-- ============================================================

-- 1) User access: free CV download credits + premium expiry
alter table public.user_access add column if not exists free_cv_credits int not null default 0;
alter table public.user_access add column if not exists premium_until timestamptz;

-- 2) Premium packages (editable from the admin panel AND Supabase Table Editor)
create table if not exists public.premium_packages (
  code text primary key,
  name text not null,
  days int not null check (days between 1 and 730),
  price int not null check (price between 1 and 100000),
  active boolean not null default true,
  sort int not null default 0,
  updated_at timestamptz not null default now()
);
alter table public.premium_packages enable row level security;
revoke all on public.premium_packages from anon, authenticated;

insert into public.premium_packages (code, name, days, price, active, sort) values
  ('7d',  '7 Days Premium',   7,   99,   true, 1),
  ('30d', '30 Days Premium',  30,  249,  true, 2),
  ('12m', '12 Months Premium', 365, 1499, true, 3)
on conflict (code) do nothing;

-- 3) Premium purchase requests (bKash payment, admin approves)
create table if not exists public.premium_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  email text,
  user_name text,
  package_code text not null,
  package_name text,
  days int not null,
  amount int not null,
  bkash_trx text,
  bkash_from text,
  status text not null default 'pending',
  admin_note text,
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by text,
  expires_at timestamptz
);
create unique index if not exists premium_requests_trx_uidx
  on public.premium_requests (upper(bkash_trx)) where bkash_trx is not null;
create index if not exists premium_requests_user_idx on public.premium_requests (user_id, created_at desc);
create index if not exists premium_requests_status_idx on public.premium_requests (status, created_at desc);
alter table public.premium_requests enable row level security;
revoke all on public.premium_requests from anon, authenticated;

-- 4) Current user's access: adds premium status and free CV credits
create or replace function public.get_my_access()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  v_is_admin boolean;
  v_pending int := 0;
  v_premium boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('authenticated', false);
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  v_is_admin := public.is_admin();
  v_premium := rec.premium_until is not null and rec.premium_until > now();

  if v_is_admin then
    select count(*) into v_pending
      from public.download_requests
     where status = 'pending';
  end if;

  return jsonb_build_object(
    'authenticated', true,
    'user_id', v_uid,
    'email', v_email,
    'status', rec.status,
    'blocked_until', rec.blocked_until,
    'reason', rec.reason,
    'free_access', (coalesce(rec.free_access, false) or v_is_admin or v_premium),
    'free_items', case when (v_is_admin or v_premium)
      then '{"cv":true,"templates":true,"appointment":true,"application":true}'::jsonb
      else coalesce(rec.free_items, '{}'::jsonb) end,
    'free_cv_credits', coalesce(rec.free_cv_credits, 0),
    'premium_until', rec.premium_until,
    'premium_active', v_premium,
    'is_admin', v_is_admin,
    'pending_requests', v_pending,
    'server_now', now()
  );
end;
$$;

-- 5) CV download request: free for admin, all-free, free items, active premium,
--    or when the user has free CV download credits (1, 2, 3 … or -1 = all).
create or replace function public.request_download(
  p_resume_name text,
  p_template_name text default null,
  p_template_id text default null,
  p_design jsonb default null,
  p_bkash_trx text default null,
  p_bkash_from text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  req public.download_requests;
  v_resume text := left(coalesce(nullif(trim(p_resume_name), ''), 'Resume'), 120);
  v_tpl text := left(coalesce(nullif(trim(p_template_name), ''), ''), 80);
  v_trx text := upper(regexp_replace(coalesce(p_bkash_trx, ''), '\s+', '', 'g'));
  v_from text := left(nullif(regexp_replace(coalesce(p_bkash_from, ''), '\s+', '', 'g'), ''), 20);
  v_quote jsonb;
  v_amount int;
  v_recent int := 0;
  v_free boolean := false;
  v_premium boolean := false;
  v_credits int := 0;
  v_use_credit boolean := false;
  v_free_note text := 'Free access granted by admin';
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  v_premium := rec.premium_until is not null and rec.premium_until > now();
  v_credits := coalesce(rec.free_cv_credits, 0);
  v_free := coalesce(rec.free_access, false) or public.is_admin() or v_premium;

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  -- Reuse an approved request that was not used yet (same resume name).
  select * into req from public.download_requests
   where user_id = v_uid and resume_name = v_resume
     and status = 'approved' and used_at is null
   order by decided_at desc nulls last
   limit 1;
  if found then
    return jsonb_build_object('ok', true, 'id', req.id, 'status', 'approved', 'reused', true,
      'amount', req.amount, 'price', greatest(0, coalesce(req.amount, 5) - 5), 'service', 5,
      'free_cv_credits', v_credits);
  end if;

  -- Per-item free access (CV / paid templates) is checked BEFORE the TrxID
  -- check, so a user with free items never has to pay.
  if not v_free then
    v_free := coalesce((rec.free_items ->> 'cv')::boolean, false)
           or coalesce((rec.free_items ->> 'templates')::boolean, false);
    if v_free then v_free_note := 'Free items granted by admin'; end if;
  end if;

  -- Free CV download credits: 1, 2, 3 … or -1 (all).
  if not v_free and v_credits <> 0 then
    v_free := true;
    v_use_credit := true;
    v_free_note := 'Free CV download credit';
  end if;

  if not v_free then
    -- A new request needs a valid bKash TrxID.
    if v_trx = '' then
      return jsonb_build_object('ok', false, 'error', 'payment_required');
    end if;
    if v_trx !~ '^[A-Z0-9]{6,30}$' then
      return jsonb_build_object('ok', false, 'error', 'invalid_trx');
    end if;

    -- Same TrxID can only be submitted once.
    if exists (select 1 from public.download_requests d where d.bkash_trx = v_trx)
       or exists (select 1 from public.premium_requests p where upper(p.bkash_trx) = v_trx) then
      return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
    end if;
  end if;

  -- Simple rate limit: stop spam and bot floods (max 6 requests per 15 minutes).
  -- Free downloads (admin / free access / premium / credits) are not limited.
  if not v_free then
    select count(*) into v_recent
      from public.download_requests
     where user_id = v_uid and created_at > now() - interval '15 minutes';
    if v_recent >= 6 then
      return jsonb_build_object('ok', false, 'error', 'rate_limited');
    end if;
  end if;

  if v_free then
    v_amount := 0;
  else
    -- Server-side amount (client amount is never trusted).
    v_quote := public.calc_download_quote(p_template_id, p_design);
    if not coalesce((v_quote ->> 'valid')::boolean, false) then
      return jsonb_build_object('ok', false, 'error', 'invalid_template');
    end if;
    v_amount := (v_quote ->> 'total')::int;
  end if;

  begin
    if v_free then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tpl, 0, nullif(v_trx, ''), v_from,
         'approved', v_free_note, now(), 'admin-free')
      returning * into req;
    else
      insert into public.download_requests (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from)
      values (v_uid, v_email, v_name, v_resume, v_tpl, v_amount, v_trx, v_from)
      returning * into req;
    end if;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
  end;

  if v_use_credit and v_credits > 0 then
    update public.user_access
       set free_cv_credits = greatest(0, coalesce(free_cv_credits, 0) - 1)
     where user_id = v_uid;
    v_credits := greatest(0, v_credits - 1);
  end if;

  if v_free then
    return jsonb_build_object('ok', true, 'id', req.id, 'status', 'approved', 'reused', false,
      'amount', 0, 'price', 0, 'service', 0, 'free', true, 'free_cv_credits', v_credits);
  end if;

  return jsonb_build_object('ok', true, 'id', req.id, 'status', 'pending', 'reused', false,
    'amount', v_amount, 'price', v_amount - 5, 'service', 5, 'free_cv_credits', v_credits);
end;
$$;

-- 6) Letter download request: premium users download letters free too.
create or replace function public.request_letter_download(
  p_resume_name text,
  p_template_name text default null,
  p_template_id text default null,
  p_bkash_trx text default null,
  p_bkash_from text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  v_email text;
  v_name text;
  req public.download_requests;
  tpl public.letter_prices;
  v_resume text := left(coalesce(nullif(trim(p_resume_name), ''), 'Letter'), 120);
  v_tname text := left(coalesce(nullif(trim(p_template_name), ''), ''), 80);
  v_trx text := upper(regexp_replace(coalesce(p_bkash_trx, ''), '\s+', '', 'g'));
  v_from text := left(nullif(regexp_replace(coalesce(p_bkash_from, ''), '\s+', '', 'g'), ''), 20);
  v_price int;
  v_recent int := 0;
  v_auto boolean := false;
  v_free boolean := false;
  v_premium boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  v_premium := rec.premium_until is not null and rec.premium_until > now();
  v_free := coalesce(rec.free_access, false) or public.is_admin() or v_premium;

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  select * into tpl from public.letter_prices where template_id = coalesce(p_template_id, '');
  if tpl.template_id is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_template');
  end if;

  -- Application letters: fixed ৳20 total and no admin approval.
  -- Appointment letters: template price + ৳5 service and admin approval.
  v_auto := (tpl.kind = 'application');
  if v_auto then
    v_price := 20;
  else
    v_price := greatest(20, least(300, tpl.price)) + 5;
  end if;

  if not v_free then
    v_free := coalesce((rec.free_items ->> case when v_auto then 'application' else 'appointment' end)::boolean, false);
  end if;

  if not v_free then
    if v_trx = '' then
      return jsonb_build_object('ok', false, 'error', 'payment_required');
    end if;
    if v_trx !~ '^[A-Z0-9]{6,30}$' then
      return jsonb_build_object('ok', false, 'error', 'invalid_trx');
    end if;

    -- Same TrxID can only be submitted once.
    if exists (select 1 from public.download_requests d where d.bkash_trx = v_trx)
       or exists (select 1 from public.premium_requests p where upper(p.bkash_trx) = v_trx) then
      return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
    end if;
  end if;

  -- Simple rate limit: max 6 requests per 15 minutes. Free downloads are not limited.
  if not v_free then
    select count(*) into v_recent
      from public.download_requests
     where user_id = v_uid and created_at > now() - interval '15 minutes';
    if v_recent >= 6 then
      return jsonb_build_object('ok', false, 'error', 'rate_limited');
    end if;
  end if;

  if v_free then
    v_price := 0;
  end if;

  begin
    if v_free then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, 0, nullif(v_trx, ''), v_from,
         'approved', 'Free access granted by admin', now(), 'admin-free')
      returning * into req;
    elseif v_auto then
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from,
         status, admin_note, decided_at, decided_by)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, v_price, v_trx, v_from,
         'approved', 'Auto-approved — Application Letter', now(), 'auto')
      returning * into req;
    else
      insert into public.download_requests
        (user_id, email, user_name, resume_name, template_name, amount, bkash_trx, bkash_from)
      values
        (v_uid, v_email, v_name, v_resume, v_tname, v_price, v_trx, v_from)
      returning * into req;
    end if;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
  end;

  if v_free then
    return jsonb_build_object('ok', true, 'id', req.id, 'status', 'approved', 'reused', false,
      'amount', 0, 'price', 0, 'service', 0, 'free', true, 'auto', true);
  end if;

  return jsonb_build_object('ok', true, 'id', req.id, 'status', req.status,
    'auto', v_auto, 'amount', v_price, 'price', v_price);
end;
$$;

-- 7) Admin: set free CV download credits (-1 = all CVs free, 0 = off, 1/2/3 = count)
create or replace function public.admin_set_free_cv_credits(
  p_user_id uuid,
  p_credits int default 0
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_email text;
  v_credits int := greatest(-1, coalesce(p_credits, 0));
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select u.email into v_email from auth.users u where u.id = p_user_id;
  if v_email is null then
    raise exception 'User not found';
  end if;

  insert into public.user_access (user_id, email, full_name, status, free_cv_credits, updated_at, updated_by)
  select u.id, u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
         'active', v_credits, now(), v_admin
    from auth.users u
   where u.id = p_user_id
  on conflict (user_id) do update
    set free_cv_credits = excluded.free_cv_credits,
        updated_at = now(),
        updated_by = v_admin;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'set_free_cv_credits', p_user_id, v_email, jsonb_build_object('credits', v_credits));

  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'free_cv_credits', v_credits);
end;
$$;

-- 8) Admin users list (adds free credits + premium expiry)
drop function if exists public.admin_list_users();

create or replace function public.admin_list_users()
returns table (
  user_id uuid,
  email text,
  full_name text,
  status text,
  blocked_until timestamptz,
  reason text,
  free_access boolean,
  free_items jsonb,
  free_cv_credits int,
  premium_until timestamptz,
  joined_at timestamptz,
  last_sign_in_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
#variable_conflict use_column
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  return query
  select
    u.id as user_id,
    u.email::text as email,
    coalesce(nullif(u.raw_user_meta_data ->> 'full_name', ''), nullif(u.raw_user_meta_data ->> 'name', ''), '')::text as full_name,
    case
      when ua.status = 'blocked' and ua.blocked_until is not null and ua.blocked_until <= now() then 'active'
      else coalesce(ua.status, 'active')
    end as status,
    case
      when ua.status = 'blocked' and (ua.blocked_until is null or ua.blocked_until > now()) then ua.blocked_until
      else null
    end as blocked_until,
    case
      when ua.status = 'blocked' and (ua.blocked_until is null or ua.blocked_until > now()) then coalesce(ua.reason, '')
      when ua.status = 'restricted' then coalesce(ua.reason, '')
      else ''
    end as reason,
    coalesce(ua.free_access, false) as free_access,
    coalesce(ua.free_items, '{}'::jsonb) as free_items,
    coalesce(ua.free_cv_credits, 0) as free_cv_credits,
    ua.premium_until,
    u.created_at as joined_at,
    u.last_sign_in_at,
    ua.updated_at
  from auth.users u
  left join public.user_access ua on ua.user_id = u.id
  order by
    case
      when ua.status = 'blocked' and (ua.blocked_until is null or ua.blocked_until > now()) then 0
      when ua.status = 'restricted' then 1
      else 2
    end,
    u.created_at desc;
end;
$$;

-- 9) Premium: public package list
create or replace function public.get_premium_packages()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'code', code, 'name', name, 'days', days, 'price', price, 'active', active, 'sort', sort
  ) order by sort, days), '[]'::jsonb)
  from public.premium_packages
  where active = true;
$$;

-- 10) Premium: user sends a bKash payment request
create or replace function public.request_premium(
  p_package_code text,
  p_bkash_trx text default null,
  p_bkash_from text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid := auth.uid();
  rec public.user_access;
  pkg public.premium_packages;
  v_email text;
  v_name text;
  v_trx text := upper(regexp_replace(coalesce(p_bkash_trx, ''), '\s+', '', 'g'));
  v_from text := left(nullif(regexp_replace(coalesce(p_bkash_from, ''), '\s+', '', 'g'), ''), 20);
  v_recent int := 0;
  req public.premium_requests;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;

  select * into pkg from public.premium_packages
   where code = coalesce(nullif(trim(p_package_code), ''), '') and active = true;
  if pkg.code is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_package');
  end if;

  if v_trx = '' then
    return jsonb_build_object('ok', false, 'error', 'payment_required');
  end if;
  if v_trx !~ '^[A-Z0-9]{6,30}$' then
    return jsonb_build_object('ok', false, 'error', 'invalid_trx');
  end if;

  if exists (select 1 from public.premium_requests p where upper(p.bkash_trx) = v_trx)
     or exists (select 1 from public.download_requests d where upper(d.bkash_trx) = v_trx) then
    return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
  end if;

  select count(*) into v_recent
    from public.premium_requests
   where user_id = v_uid and created_at > now() - interval '15 minutes';
  if v_recent >= 6 then
    return jsonb_build_object('ok', false, 'error', 'rate_limited');
  end if;

  begin
    insert into public.premium_requests
      (user_id, email, user_name, package_code, package_name, days, amount, bkash_trx, bkash_from)
    values
      (v_uid, v_email, v_name, pkg.code, pkg.name, pkg.days, pkg.price, v_trx, v_from)
    returning * into req;
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'duplicate_trx');
  end;

  return jsonb_build_object('ok', true, 'id', req.id, 'status', 'pending',
    'amount', pkg.price, 'days', pkg.days, 'package_name', pkg.name);
end;
$$;

-- 11) Premium: poll the caller's own request
create or replace function public.get_my_premium_request(p_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, auth
as $$
  select jsonb_build_object(
    'id', r.id, 'status', r.status, 'package_name', r.package_name, 'days', r.days,
    'amount', r.amount, 'admin_note', r.admin_note, 'created_at', r.created_at,
    'decided_at', r.decided_at, 'expires_at', r.expires_at
  )
  from public.premium_requests r
  where r.id = p_id and r.user_id = auth.uid();
$$;

-- 12) Admin: list premium requests
create or replace function public.admin_list_premium_requests(p_status text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth
as $$
declare
  v_out jsonb;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc), '[]'::jsonb)
    into v_out
    from (
      select r.*
      from public.premium_requests r
      where coalesce(nullif(trim(p_status), ''), null) is null or r.status = p_status
    ) x;
  return v_out;
end;
$$;

-- 13) Admin: accept or reject a premium payment request
create or replace function public.admin_decide_premium_request(
  p_id uuid,
  p_decision text,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  req public.premium_requests;
  v_base timestamptz;
  v_until timestamptz;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select * into req from public.premium_requests where id = p_id for update;
  if req.id is null then
    raise exception 'Request not found';
  end if;
  if req.status <> 'pending' then
    raise exception 'Request already decided';
  end if;

  if p_decision = 'approved' then
    select premium_until into v_base from public.user_access where user_id = req.user_id;
    v_until := greatest(coalesce(v_base, now()), now()) + make_interval(days => req.days);

    insert into public.user_access (user_id, email, full_name, status, premium_until, updated_at, updated_by)
    select u.id, u.email,
           coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
           'active', v_until, now(), v_admin
      from auth.users u where u.id = req.user_id
    on conflict (user_id) do update
      set premium_until = excluded.premium_until,
          updated_at = now(),
          updated_by = v_admin;

    update public.premium_requests
       set status = 'approved', admin_note = p_note, decided_at = now(),
           decided_by = v_admin, expires_at = v_until
     where id = p_id;

    insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
    values (v_admin, 'approve_premium', req.user_id, req.email,
            jsonb_build_object('package', req.package_code, 'days', req.days, 'until', v_until));

    return jsonb_build_object('ok', true, 'status', 'approved', 'expires_at', v_until);
  elsif p_decision = 'rejected' then
    update public.premium_requests
       set status = 'rejected', admin_note = p_note, decided_at = now(), decided_by = v_admin
     where id = p_id;
    insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
    values (v_admin, 'reject_premium', req.user_id, req.email,
            jsonb_build_object('package', req.package_code));
    return jsonb_build_object('ok', true, 'status', 'rejected');
  else
    raise exception 'Invalid decision';
  end if;
end;
$$;

-- 13b) Admin: list every premium package (active and inactive)
create or replace function public.admin_list_premium_packages()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(p) order by p.sort, p.days), '[]'::jsonb)
    from public.premium_packages p
  );
end;
$$;

-- 14) Admin: give premium directly (no payment) for 7d / 30d / 12m
create or replace function public.admin_grant_premium(
  p_user_id uuid,
  p_package_code text default '30d'
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  pkg public.premium_packages;
  v_email text;
  v_base timestamptz;
  v_until timestamptz;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select * into pkg from public.premium_packages where code = coalesce(nullif(trim(p_package_code), ''), '');
  if pkg.code is null then
    raise exception 'Package not found';
  end if;

  select u.email into v_email from auth.users u where u.id = p_user_id;
  if v_email is null then
    raise exception 'User not found';
  end if;

  select premium_until into v_base from public.user_access where user_id = p_user_id;
  v_until := greatest(coalesce(v_base, now()), now()) + make_interval(days => pkg.days);

  insert into public.user_access (user_id, email, full_name, status, premium_until, updated_at, updated_by)
  select u.id, u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', ''),
         'active', v_until, now(), v_admin
    from auth.users u where u.id = p_user_id
  on conflict (user_id) do update
    set premium_until = excluded.premium_until,
        updated_at = now(),
        updated_by = v_admin;

  insert into public.admin_logs (admin_email, action, target_user_id, target_email, details)
  values (v_admin, 'grant_premium', p_user_id, v_email,
          jsonb_build_object('package', pkg.code, 'days', pkg.days, 'until', v_until));

  return jsonb_build_object('ok', true, 'user_id', p_user_id, 'premium_until', v_until, 'package', pkg.code);
end;
$$;

-- 15) Admin: edit a premium package price / active state
create or replace function public.admin_update_premium_package(
  p_code text,
  p_price int,
  p_active boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_admin text := public.current_email();
  v_code text := coalesce(nullif(trim(p_code), ''), '');
  v_price int := greatest(1, least(100000, coalesce(p_price, 0)));
  pkg public.premium_packages;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  update public.premium_packages
     set price = v_price, active = coalesce(p_active, true), updated_at = now()
   where code = v_code
  returning * into pkg;
  if pkg.code is null then
    raise exception 'Package not found';
  end if;

  insert into public.admin_logs (admin_email, action, details)
  values (v_admin, 'update_premium_package',
          jsonb_build_object('code', pkg.code, 'price', pkg.price, 'active', pkg.active));

  return jsonb_build_object('ok', true, 'code', pkg.code, 'price', pkg.price, 'active', pkg.active);
end;
$$;

-- 16) Grants
revoke all on function public.get_my_access() from public, anon;
grant execute on function public.get_my_access() to authenticated;
revoke all on function public.request_download(text, text, text, jsonb, text, text) from public, anon;
grant execute on function public.request_download(text, text, text, jsonb, text, text) to authenticated;
revoke all on function public.request_letter_download(text, text, text, text, text) from public, anon;
grant execute on function public.request_letter_download(text, text, text, text, text) to authenticated;
revoke all on function public.admin_list_users() from public, anon;
grant execute on function public.admin_list_users() to authenticated;
revoke all on function public.admin_set_free_cv_credits(uuid, int) from public, anon;
grant execute on function public.admin_set_free_cv_credits(uuid, int) to authenticated;
revoke all on function public.get_premium_packages() from public;
grant execute on function public.get_premium_packages() to anon, authenticated;
revoke all on function public.request_premium(text, text, text) from public, anon;
grant execute on function public.request_premium(text, text, text) to authenticated;
revoke all on function public.get_my_premium_request(uuid) from public, anon;
grant execute on function public.get_my_premium_request(uuid) to authenticated;
revoke all on function public.admin_list_premium_requests(text) from public, anon;
grant execute on function public.admin_list_premium_requests(text) to authenticated;
revoke all on function public.admin_list_premium_packages() from public, anon;
grant execute on function public.admin_list_premium_packages() to authenticated;
revoke all on function public.admin_decide_premium_request(uuid, text, text) from public, anon;
grant execute on function public.admin_decide_premium_request(uuid, text, text) to authenticated;
revoke all on function public.admin_grant_premium(uuid, text) from public, anon;
grant execute on function public.admin_grant_premium(uuid, text) to authenticated;
revoke all on function public.admin_update_premium_package(text, int, boolean) from public, anon;
grant execute on function public.admin_update_premium_package(text, int, boolean) to authenticated;

notify pgrst, 'reload schema';

-- 17) Prices for all CV templates (৳10–৳60 by design value:
--     category base + layout bonus — same formula as js/pricing.js)
alter table public.template_prices drop constraint if exists template_prices_price_check;
alter table public.template_prices add constraint template_prices_price_check check (price between 10 and 60);

-- 200 original templates
insert into public.template_prices (template_id, price, archetype, base_font, category) values
  ('aurora', 37, 'sidebar-left', 'inter', 'modern'),
  ('indigo-wave', 41, 'banner-split', 'plusjakarta', 'modern'),
  ('cobalt', 37, 'sidebar-right', 'librebaskerville', 'modern'),
  ('prism', 35, 'minimal-teal', 'spacegrotesk', 'modern'),
  ('slate', 36, 'classic-boxed', 'merriweather', 'modern'),
  ('nova', 37, 'timeline', 'poppins', 'modern'),
  ('vivid', 41, 'banner-split', 'outfit', 'modern'),
  ('lumen', 33, 'ats-pure', 'robotoslab', 'modern'),
  ('halo', 35, 'europass', 'ibmplex', 'modern'),
  ('apex', 36, 'bd-table', 'lora', 'modern'),
  ('orbit', 37, 'sidebar-right', 'montserrat', 'modern'),
  ('zenith', 39, 'banner-bd', 'manrope', 'modern'),
  ('drift', 35, 'minimal-teal', 'jetbrains', 'modern'),
  ('spectrum', 38, 'sidebar-bars', 'sourcesans', 'modern'),
  ('flux', 37, 'timeline', 'cormorant', 'modern'),
  ('nebula', 37, 'sidebar-left', 'dmsans', 'modern'),
  ('lattice-pro', 30, 'classic-boxed', 'playfair', 'professional'),
  ('corporate', 30, 'bd-table', 'inter', 'professional'),
  ('sterling', 33, 'banner-bd', 'plusjakarta', 'professional'),
  ('stockholm', 31, 'sidebar-left', 'librebaskerville', 'professional'),
  ('executive-line', 33, 'banner-bd', 'spacegrotesk', 'professional'),
  ('meridian', 30, 'bd-table', 'merriweather', 'professional'),
  ('vertex', 31, 'sidebar-right', 'poppins', 'professional'),
  ('portfolio-pro', 29, 'minimal-teal', 'outfit', 'professional'),
  ('classic-pro', 30, 'classic-boxed', 'robotoslab', 'professional'),
  ('summit', 33, 'banner-bd', 'ibmplex', 'professional'),
  ('chancery', 30, 'classic-boxed', 'lora', 'professional'),
  ('ledger', 30, 'bd-table', 'montserrat', 'professional'),
  ('regent', 31, 'sidebar-left', 'manrope', 'professional'),
  ('broadstreet', 33, 'banner-bd', 'jetbrains', 'professional'),
  ('whitespace', 16, 'ats-pure', 'sourcesans', 'minimal'),
  ('quill', 19, 'classic-boxed', 'cormorant', 'minimal'),
  ('muse', 18, 'minimal-teal', 'dmsans', 'minimal'),
  ('plain-mark', 16, 'ats-pure', 'playfair', 'minimal'),
  ('paper', 19, 'classic-boxed', 'inter', 'minimal'),
  ('ink', 16, 'ats-pure', 'plusjakarta', 'minimal'),
  ('quiet', 20, 'sidebar-left', 'librebaskerville', 'minimal'),
  ('serif', 18, 'europass', 'spacegrotesk', 'minimal'),
  ('air', 16, 'ats-pure', 'merriweather', 'minimal'),
  ('calm', 18, 'minimal-teal', 'poppins', 'minimal'),
  ('stone', 19, 'classic-boxed', 'outfit', 'minimal'),
  ('leaf', 20, 'sidebar-left', 'robotoslab', 'minimal'),
  ('sunset-pop', 47, 'minimal-teal', 'ibmplex', 'creative'),
  ('aurora-pop', 53, 'banner-split', 'lora', 'creative'),
  ('funky-bunch', 50, 'sidebar-bars', 'montserrat', 'creative'),
  ('palette', 49, 'sidebar-right', 'manrope', 'creative'),
  ('bold-studio', 53, 'banner-split', 'jetbrains', 'creative'),
  ('mosaic', 49, 'timeline', 'sourcesans', 'creative'),
  ('confetti', 53, 'banner-split', 'cormorant', 'creative'),
  ('bauhaus', 50, 'sidebar-bars', 'dmsans', 'creative'),
  ('inkwell', 48, 'classic-boxed', 'playfair', 'creative'),
  ('collage', 49, 'timeline', 'inter', 'creative'),
  ('wavelength', 53, 'banner-split', 'plusjakarta', 'creative'),
  ('neon-mint', 49, 'sidebar-right', 'librebaskerville', 'creative'),
  ('boardroom', 58, 'banner-bd', 'spacegrotesk', 'executive'),
  ('capstone', 55, 'bd-table', 'merriweather', 'executive'),
  ('director', 58, 'sidebar-dark', 'poppins', 'executive'),
  ('c-suite', 54, 'europass', 'outfit', 'executive'),
  ('legacy', 55, 'classic-boxed', 'robotoslab', 'executive'),
  ('chairman', 58, 'banner-bd', 'ibmplex', 'executive'),
  ('titan', 58, 'sidebar-dark', 'lora', 'executive'),
  ('pinnacle', 55, 'classic-boxed', 'montserrat', 'executive'),
  ('chancellor', 54, 'europass', 'manrope', 'executive'),
  ('magnate', 55, 'bd-table', 'jetbrains', 'executive'),
  ('fresh-grad', 22, 'minimal-teal', 'sourcesans', 'student'),
  ('campus-launch', 24, 'sidebar-left', 'cormorant', 'student'),
  ('newcomer', 24, 'timeline', 'dmsans', 'student'),
  ('intern', 20, 'ats-pure', 'playfair', 'student'),
  ('first-step', 23, 'classic-boxed', 'inter', 'student'),
  ('fresher', 24, 'sidebar-left', 'plusjakarta', 'student'),
  ('launchpad', 24, 'timeline', 'librebaskerville', 'student'),
  ('deans-list', 23, 'classic-boxed', 'spacegrotesk', 'student'),
  ('junior', 22, 'minimal-teal', 'merriweather', 'student'),
  ('pathfinder', 24, 'sidebar-left', 'poppins', 'student'),
  ('bright-start', 20, 'ats-pure', 'outfit', 'student'),
  ('campus-pro', 26, 'banner-bd', 'robotoslab', 'student'),
  ('scholar', 40, 'europass', 'ibmplex', 'academic'),
  ('researcher', 41, 'classic-boxed', 'lora', 'academic'),
  ('thesis', 41, 'bd-table', 'montserrat', 'academic'),
  ('dissertation', 41, 'classic-boxed', 'manrope', 'academic'),
  ('laureate', 40, 'europass', 'jetbrains', 'academic'),
  ('fellow', 42, 'sidebar-left', 'sourcesans', 'academic'),
  ('monograph', 41, 'bd-table', 'cormorant', 'academic'),
  ('syllabus', 41, 'classic-boxed', 'dmsans', 'academic'),
  ('tenure', 40, 'europass', 'playfair', 'academic'),
  ('citation', 38, 'ats-pure', 'inter', 'academic'),
  ('pure-ats', 10, 'ats-pure', 'plusjakarta', 'ats'),
  ('robot-ready', 10, 'ats-table', 'librebaskerville', 'ats'),
  ('bullet-proof', 13, 'classic-boxed', 'spacegrotesk', 'ats'),
  ('clear-text', 10, 'ats-pure', 'merriweather', 'ats'),
  ('keyword-pro', 10, 'ats-pure', 'poppins', 'ats'),
  ('recruiter', 13, 'classic-boxed', 'outfit', 'ats'),
  ('simple-scan', 10, 'ats-pure', 'robotoslab', 'ats'),
  ('plain-pro', 10, 'ats-table', 'ibmplex', 'ats'),
  ('fast-parse', 10, 'ats-pure', 'lora', 'ats'),
  ('core-ats', 10, 'ats-table', 'montserrat', 'ats'),
  ('applicant', 10, 'ats-pure', 'manrope', 'ats'),
  ('talent-scan', 13, 'classic-boxed', 'jetbrains', 'ats'),
  ('career-plain', 10, 'ats-pure', 'sourcesans', 'ats'),
  ('std-resume', 10, 'ats-table', 'cormorant', 'ats'),
  ('vertex-wave', 37, 'sidebar-left', 'dmsans', 'modern'),
  ('pulse', 37, 'timeline', 'playfair', 'modern'),
  ('beacon', 41, 'banner-split', 'inter', 'modern'),
  ('horizon', 35, 'minimal-teal', 'plusjakarta', 'modern'),
  ('quartz', 37, 'sidebar-right', 'librebaskerville', 'modern'),
  ('signal', 33, 'ats-pure', 'spacegrotesk', 'modern'),
  ('canvas-pro', 41, 'banner-split', 'merriweather', 'modern'),
  ('glacier', 35, 'europass', 'poppins', 'modern'),
  ('kinetic', 38, 'sidebar-bars', 'outfit', 'modern'),
  ('lucid', 36, 'classic-boxed', 'robotoslab', 'modern'),
  ('modular', 37, 'timeline', 'ibmplex', 'modern'),
  ('northstar', 37, 'sidebar-left', 'lora', 'modern'),
  ('polaris', 35, 'europass', 'montserrat', 'modern'),
  ('stripe-line', 36, 'bd-table', 'manrope', 'modern'),
  ('aldgate', 30, 'classic-boxed', 'jetbrains', 'professional'),
  ('archway', 30, 'bd-table', 'sourcesans', 'professional'),
  ('barrister', 33, 'banner-bd', 'cormorant', 'professional'),
  ('cambridge', 30, 'classic-boxed', 'dmsans', 'professional'),
  ('cardinal', 31, 'sidebar-left', 'playfair', 'professional'),
  ('charter', 29, 'europass', 'inter', 'professional'),
  ('civic', 30, 'bd-table', 'plusjakarta', 'professional'),
  ('clarendon', 30, 'classic-boxed', 'librebaskerville', 'professional'),
  ('concord', 33, 'banner-bd', 'spacegrotesk', 'professional'),
  ('cornwall', 31, 'sidebar-right', 'merriweather', 'professional'),
  ('guildhall', 30, 'classic-boxed', 'poppins', 'professional'),
  ('harvard-line', 33, 'banner-bd', 'outfit', 'professional'),
  ('jubilee', 30, 'bd-table', 'robotoslab', 'professional'),
  ('kensington', 31, 'sidebar-left', 'ibmplex', 'professional'),
  ('cotton', 16, 'ats-pure', 'lora', 'minimal'),
  ('dawn', 18, 'minimal-teal', 'montserrat', 'minimal'),
  ('fern', 19, 'classic-boxed', 'manrope', 'minimal'),
  ('linen', 18, 'europass', 'jetbrains', 'minimal'),
  ('mist', 16, 'ats-pure', 'sourcesans', 'minimal'),
  ('nordic', 20, 'sidebar-left', 'cormorant', 'minimal'),
  ('pebble', 19, 'classic-boxed', 'dmsans', 'minimal'),
  ('reed', 18, 'europass', 'playfair', 'minimal'),
  ('sage', 18, 'minimal-teal', 'inter', 'minimal'),
  ('still', 16, 'ats-pure', 'plusjakarta', 'minimal'),
  ('timber', 19, 'classic-boxed', 'librebaskerville', 'minimal'),
  ('willow', 20, 'sidebar-left', 'spacegrotesk', 'minimal'),
  ('artisan', 53, 'banner-split', 'merriweather', 'creative'),
  ('brushline', 47, 'minimal-teal', 'poppins', 'creative'),
  ('chroma', 50, 'sidebar-bars', 'outfit', 'creative'),
  ('doodle', 49, 'timeline', 'robotoslab', 'creative'),
  ('fresco', 48, 'classic-boxed', 'ibmplex', 'creative'),
  ('graffiti', 53, 'banner-split', 'lora', 'creative'),
  ('kairos', 49, 'sidebar-right', 'montserrat', 'creative'),
  ('lumen-pop', 49, 'timeline', 'manrope', 'creative'),
  ('mandala', 49, 'sidebar-left', 'jetbrains', 'creative'),
  ('papier', 47, 'europass', 'sourcesans', 'creative'),
  ('retro-print', 51, 'banner-bd', 'cormorant', 'creative'),
  ('studio-noir', 51, 'sidebar-dark', 'dmsans', 'creative'),
  ('boardroom-elite', 58, 'banner-bd', 'playfair', 'executive'),
  ('chair', 58, 'sidebar-dark', 'inter', 'executive'),
  ('chief', 54, 'europass', 'plusjakarta', 'executive'),
  ('echelon', 55, 'bd-table', 'librebaskerville', 'executive'),
  ('emeritus', 55, 'classic-boxed', 'spacegrotesk', 'executive'),
  ('grandee', 58, 'banner-bd', 'merriweather', 'executive'),
  ('helmsman', 56, 'sidebar-left', 'poppins', 'executive'),
  ('mandarin', 54, 'europass', 'outfit', 'executive'),
  ('premier', 55, 'bd-table', 'robotoslab', 'executive'),
  ('sovereign', 55, 'classic-boxed', 'ibmplex', 'executive'),
  ('apprentice', 23, 'classic-boxed', 'lora', 'student'),
  ('campus-ace', 22, 'minimal-teal', 'montserrat', 'student'),
  ('coed', 20, 'ats-pure', 'manrope', 'student'),
  ('college-pro', 24, 'sidebar-left', 'jetbrains', 'student'),
  ('freshman', 24, 'timeline', 'sourcesans', 'student'),
  ('grad-launch', 22, 'minimal-teal', 'cormorant', 'student'),
  ('headstart', 20, 'ats-pure', 'dmsans', 'student'),
  ('junior-pro', 26, 'banner-bd', 'playfair', 'student'),
  ('major', 23, 'classic-boxed', 'inter', 'student'),
  ('next-step', 24, 'sidebar-left', 'plusjakarta', 'student'),
  ('rookie', 24, 'timeline', 'librebaskerville', 'student'),
  ('scholar-start', 22, 'europass', 'spacegrotesk', 'student'),
  ('trainee', 20, 'ats-table', 'merriweather', 'student'),
  ('uni-starter', 23, 'classic-boxed', 'poppins', 'student'),
  ('citation-pro', 41, 'classic-boxed', 'outfit', 'academic'),
  ('dissertation-pro', 41, 'bd-table', 'robotoslab', 'academic'),
  ('lecturer', 40, 'europass', 'ibmplex', 'academic'),
  ('postdoc', 42, 'sidebar-left', 'lora', 'academic'),
  ('professor', 41, 'classic-boxed', 'montserrat', 'academic'),
  ('publication', 41, 'bd-table', 'manrope', 'academic'),
  ('research-pro', 40, 'europass', 'jetbrains', 'academic'),
  ('scholar-pro', 41, 'classic-boxed', 'sourcesans', 'academic'),
  ('thesis-pro', 38, 'ats-pure', 'cormorant', 'academic'),
  ('university', 40, 'europass', 'dmsans', 'academic'),
  ('ats-essential', 10, 'ats-pure', 'playfair', 'ats'),
  ('ats-first', 10, 'ats-table', 'inter', 'ats'),
  ('ats-ready', 10, 'ats-pure', 'plusjakarta', 'ats'),
  ('ats-standard', 10, 'ats-table', 'librebaskerville', 'ats'),
  ('ats-select', 10, 'ats-pure', 'spacegrotesk', 'ats'),
  ('ats-simple', 10, 'ats-pure', 'merriweather', 'ats'),
  ('ats-smart', 10, 'ats-pure', 'poppins', 'ats'),
  ('ats-sure', 13, 'classic-boxed', 'outfit', 'ats'),
  ('ats-trust', 10, 'ats-table', 'robotoslab', 'ats'),
  ('clean-track', 10, 'ats-pure', 'ibmplex', 'ats'),
  ('hire-ready', 13, 'classic-boxed', 'lora', 'ats'),
  ('plain-scan', 10, 'ats-pure', 'montserrat', 'ats'),
  ('resume-base', 10, 'ats-table', 'manrope', 'ats'),
  ('scan-pro', 10, 'ats-pure', 'jetbrains', 'ats')
on conflict (template_id) do update
  set price = excluded.price,
      archetype = excluded.archetype,
      base_font = excluded.base_font,
      category = excluded.category;

-- 500 named templates (js/templates-extra.js) — same formula as js/pricing.js
with adj(a, ai) as (
  select * from unnest(array['Aurel','Bold','Civic','Dawn','Elite','Grand','Halo','Ivy','Jade','Keen','Lumen','Mint','Noble','Onyx','Prime','Quill','Rise','Swift','Trust','Urban','Vista','Wave','Zen','Apex','Focus']) with ordinality as t(a, ai)
),
noun(n, ni) as (
  select * from unnest(array['Pro','Edge','Line','Craft','Frame','Grid','Path','Point','Works','Lab','Space','View','Star','Core','Flow','Form','Shift','Desk','Zone','Hub']) with ordinality as t(n, ni)
),
cats(c, ci) as (
  select * from unnest(array['modern','professional','minimal','creative','executive','student','academic','ats']) with ordinality as t(c, ci)
),
archs(a, ai) as (
  select * from unnest(array['sidebar-left','sidebar-right','minimal-teal','classic-boxed','timeline','banner-bd','banner-split','sidebar-bars','sidebar-dark','europass','bd-table','ats-pure','ats-table']) with ordinality as t(a, ai)
),
fonts(ft, fni) as (
  select * from unnest(array['inter','poppins','montserrat','dmsans','spacegrotesk','ibmplex','sourcesans','plusjakarta','outfit','manrope','playfair','merriweather','lora','cormorant','librebaskerville','robotoslab','jetbrains']) with ordinality as t(ft, fni)
),
g as (
  select i,
    (select a from adj where ai = (i % 25) + 1) as adjw,
    (select n from noun where ni = ((i / 25) % 20) + 1) as nounw,
    (select c from cats where ci = (i % 8) + 1) as cat,
    (select a from archs where ai = ((i * 5) % 13) + 1) as arch,
    (select ft from fonts where fni = ((((200 + i) * 7) % 17) + 1)) as font
  from generate_series(0, 499) as i
),
calc as (
  select
    'en-' || lower(regexp_replace(adjw || ' ' || nounw, '[^A-Za-z0-9]+', '-', 'g')) as template_id,
    least(60, greatest(10,
      (case cat when 'ats' then 10 when 'minimal' then 16 when 'student' then 20 when 'professional' then 27 when 'modern' then 33 when 'academic' then 38 when 'creative' then 45 when 'executive' then 52 end)
      + (case arch when 'ats-pure' then 0 when 'ats-table' then 0 when 'europass' then 2 when 'minimal-teal' then 2 when 'classic-boxed' then 3 when 'bd-table' then 3 when 'sidebar-left' then 4 when 'sidebar-right' then 4 when 'timeline' then 4 when 'sidebar-bars' then 5 when 'sidebar-dark' then 6 when 'banner-bd' then 6 when 'banner-split' then 8 end)
    )) as price,
    arch, font, cat
  from g
)
insert into public.template_prices (template_id, price, archetype, base_font, category)
select template_id, price, arch, font, cat from calc
on conflict (template_id) do update
  set price = excluded.price,
      archetype = excluded.archetype,
      base_font = excluded.base_font,
      category = excluded.category;

-- 1,000 BD-person templates (js/templates-extra2.js: Bangladeshi names, companies, serial text)
with firsts(f, fi) as (
  select * from unnest(array['Arif','Rahim','Karim','Nadia','Farhana','Tanvir','Sajid','Mim','Nusrat','Shakib','Mahmud','Sabbir','Imran','Rashed','Jannat','Ayesha','Fahim','Rakib','Sumaiya','Tahsin','Mehedi','Nazmul','Rezaul','Sahana','Tariq','Ullash','Wahid','Yasin','Zubair','Anika','Bappy','Chandan','Delwar','Ehsan','Faria','Golam','Habib','Ishita','Jamil','Kamrul','Liton','Mazhar','Nadim','Obayed','Parvez','Quddus','Rafiq','Shafiq','Tania','Utpal']) with ordinality as t(f, fi)
),
lasts(l, li) as (
  select * from unnest(array['Hasan','Hossain','Islam','Rahman','Ahmed','Chowdhury','Khan','Sarker','Mia','Uddin','Akter','Khatun','Ali','Alam','Mahbub','Siddique','Talukder','Bhuiyan','Mondal','Sheikh']) with ordinality as t(l, li)
),
cats(c, ci) as (
  select * from unnest(array['modern','professional','minimal','creative','executive','student','academic','ats']) with ordinality as t(c, ci)
),
archs(a, ai) as (
  select * from unnest(array['sidebar-left','sidebar-right','minimal-teal','classic-boxed','timeline','banner-bd','banner-split','sidebar-bars','sidebar-dark','europass','bd-table','ats-pure','ats-table']) with ordinality as t(a, ai)
),
fonts(ft, fni) as (
  select * from unnest(array['inter','poppins','montserrat','dmsans','spacegrotesk','ibmplex','sourcesans','plusjakarta','outfit','manrope','playfair','merriweather','lora','cormorant','librebaskerville','robotoslab','jetbrains']) with ordinality as t(ft, fni)
),
g as (
  select i,
    (select f from firsts where fi = (i % 50) + 1) as first_name,
    (select l from lasts where li = ((i / 50) % 20) + 1) as last_name,
    (select c from cats where ci = (i % 8) + 1) as cat,
    (select a from archs where ai = (((i * 5) + 3) % 13) + 1) as arch,
    (select ft from fonts where fni = ((((700 + i) * 7) % 17) + 1)) as font
  from generate_series(0, 999) as i
),
calc as (
  select
    'bd-' || lower(regexp_replace(first_name || '-' || last_name, '[^A-Za-z0-9]+', '-', 'g')) as template_id,
    least(60, greatest(10,
      (case cat when 'ats' then 10 when 'minimal' then 16 when 'student' then 20 when 'professional' then 27 when 'modern' then 33 when 'academic' then 38 when 'creative' then 45 when 'executive' then 52 end)
      + (case arch when 'ats-pure' then 0 when 'ats-table' then 0 when 'europass' then 2 when 'minimal-teal' then 2 when 'classic-boxed' then 3 when 'bd-table' then 3 when 'sidebar-left' then 4 when 'sidebar-right' then 4 when 'timeline' then 4 when 'sidebar-bars' then 5 when 'sidebar-dark' then 6 when 'banner-bd' then 6 when 'banner-split' then 8 end)
    )) as price,
    arch, font, cat
  from g
)
insert into public.template_prices (template_id, price, archetype, base_font, category)
select template_id, price, arch, font, cat from calc
on conflict (template_id) do update
  set price = excluded.price,
      archetype = excluded.archetype,
      base_font = excluded.base_font,
      category = excluded.category;

notify pgrst, 'reload schema';

-- 18) Price comes only from template_prices; client design JSON is ignored
create or replace function public.calc_download_quote(p_template_id text, p_design jsonb default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  tpl public.template_prices;
  v_price int;
begin
  -- The price comes ONLY from public.template_prices. The client design JSON
  -- (archetype, font, photoShow, extraSections ...) is ignored, so design
  -- changes made in the browser never change the amount.
  select * into tpl from public.template_prices where template_id = coalesce(p_template_id, '');
  if tpl.template_id is null then
    return jsonb_build_object('valid', false, 'error', 'invalid_template');
  end if;

  v_price := greatest(10, least(60, tpl.price));

  return jsonb_build_object(
    'valid', true,
    'template_id', tpl.template_id,
    'price', v_price,
    'service', 5,
    'total', v_price + 5
  );
end;
$$;

notify pgrst, 'reload schema';
