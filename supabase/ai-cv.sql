-- ============================================================
-- CVNova — AI CV Maker (account only)
-- Run once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again.
--
-- Free plan   : 1 AI CV (counted when the AI successfully builds the CV).
-- Premium plan: unlimited AI CVs (premium_until > now()), admin also unlimited.
-- Free plan PDF has a CVNova watermark; premium/admin can download a clean PDF.
-- ============================================================

alter table public.user_access
  add column if not exists ai_cv_used int not null default 0;

-- Current user's AI CV allowance.
create or replace function public.get_my_ai_cv_status()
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
  v_admin boolean := false;
  v_premium boolean := false;
  v_used int := 0;
  v_can boolean := false;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'authenticated', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);

  v_admin := public.is_admin();
  v_premium := coalesce(rec.premium_until is not null and rec.premium_until > now(), false) or v_admin;
  v_used := coalesce(rec.ai_cv_used, 0);
  v_can := (rec.status = 'active') and (v_premium or v_used < 1);

  return jsonb_build_object(
    'ok', true,
    'authenticated', true,
    'status', rec.status,
    'reason', rec.reason,
    'blocked_until', rec.blocked_until,
    'premium_active', v_premium,
    'premium_until', rec.premium_until,
    'is_admin', v_admin,
    'used', v_used,
    'limit', case when v_premium then -1 else 1 end,
    'remaining', case when v_premium then -1 else greatest(0, 1 - v_used) end,
    'can_create', v_can
  );
end;
$$;

-- Consume one AI CV after the CV is successfully generated.
-- Premium and admin users are not counted. Free users get exactly one.
create or replace function public.consume_ai_cv()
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
  v_admin boolean := false;
  v_premium boolean := false;
  v_used int := 0;
  v_limit int := 1;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_signed_in');
  end if;

  select u.email,
         coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')
    into v_email, v_name
    from auth.users u where u.id = v_uid;

  rec := public.sync_user_access(v_uid, v_email, v_name);
  select * into rec from public.user_access where user_id = v_uid for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'unavailable');
  end if;

  if rec.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'blocked', 'status', 'blocked',
      'blocked_until', rec.blocked_until, 'reason', rec.reason);
  end if;
  if rec.status = 'restricted' then
    return jsonb_build_object('ok', false, 'error', 'restricted', 'status', 'restricted', 'reason', rec.reason);
  end if;

  v_admin := public.is_admin();
  v_premium := coalesce(rec.premium_until is not null and rec.premium_until > now(), false) or v_admin;

  if not v_premium then
    if coalesce(rec.ai_cv_used, 0) >= 1 then
      return jsonb_build_object('ok', false, 'error', 'ai_limit', 'used', coalesce(rec.ai_cv_used, 0), 'limit', 1);
    end if;
    update public.user_access
       set ai_cv_used = coalesce(ai_cv_used, 0) + 1,
           updated_at = now(),
           updated_by = 'ai-cv'
     where user_id = v_uid
    returning ai_cv_used into v_used;
    v_limit := 1;
  else
    v_used := coalesce(rec.ai_cv_used, 0);
    v_limit := -1;
  end if;

  return jsonb_build_object(
    'ok', true,
    'premium_active', v_premium,
    'is_admin', v_admin,
    'used', v_used,
    'limit', v_limit,
    'remaining', case when v_limit < 0 then -1 else greatest(0, v_limit - v_used) end
  );
end;
$$;

-- Admin panel helper: list AI CV usage per user.
create or replace function public.admin_ai_cv_usage()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.is_admin() then
    return jsonb_build_object('ok', false, 'error', 'forbidden');
  end if;
  return jsonb_build_object('ok', true, 'users', coalesce((
    select jsonb_agg(jsonb_build_object(
      'user_id', u.user_id,
      'email', u.email,
      'full_name', u.full_name,
      'ai_cv_used', coalesce(u.ai_cv_used, 0),
      'premium_active', (u.premium_until is not null and u.premium_until > now())
    ) order by coalesce(u.ai_cv_used, 0) desc, u.email)
    from public.user_access u
    where coalesce(u.ai_cv_used, 0) > 0
  ), '[]'::jsonb));
end;
$$;

revoke all on function public.get_my_ai_cv_status() from public, anon;
revoke all on function public.consume_ai_cv() from public, anon;
revoke all on function public.admin_ai_cv_usage() from public, anon;
grant execute on function public.get_my_ai_cv_status() to authenticated;
grant execute on function public.consume_ai_cv() to authenticated;
grant execute on function public.admin_ai_cv_usage() to authenticated;

notify pgrst, 'reload schema';
