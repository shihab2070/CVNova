-- ============================================================
-- CVNova — Admin data cleanup (Users / Logins / Accounts / Traffic / Logs)
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again (idempotent). It also replaces the older log-cleanup
-- functions, so this one file turns on every Delete / Clear all button.
--
-- Adds admin-only functions:
--   admin_delete_user(p_user_id)  – delete one account (auth user). Its
--                                   users / login_records / user_access /
--                                   download request rows are removed by the
--                                   existing ON DELETE CASCADE rules.
--   admin_clear_users()           – delete every account except the owner
--                                   account and the calling admin.
--   admin_delete_visit(p_id)      – delete one traffic (visitor) row.
--   admin_clear_visits()          – delete every traffic (visitor) row.
--   admin_delete_log(p_id)        – delete one activity log row.
--   admin_clear_logs()            – delete every activity log row.
--
-- Every DELETE has a WHERE clause, because Supabase blocks a DELETE without
-- one ("DELETE requires a WHERE clause"). That was why Clear all logs failed.
--
-- The owner accounts (mdshihabshak62@gmail.com, mdshihabshak5@gmail.com) and
-- your own account can never be deleted. These cleanup actions are not written
-- to the activity log.
-- ============================================================

create or replace function public.admin_delete_user(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_email text;
  v_count int := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  select lower(coalesce(u.email, '')) into v_email from auth.users u where u.id = p_user_id;
  if v_email is null then
    raise exception 'user not found';
  end if;

  if p_user_id = auth.uid() then
    raise exception 'You cannot delete your own account';
  end if;
  if v_email in ('mdshihabshak62@gmail.com', 'mdshihabshak5@gmail.com') then
    raise exception 'The owner account cannot be deleted';
  end if;

  delete from auth.users where id = p_user_id;
  get diagnostics v_count = row_count;

  return jsonb_build_object('ok', true, 'deleted', v_count);
end;
$$;

create or replace function public.admin_clear_users()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_count int := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  delete from auth.users u
   where u.id is distinct from auth.uid()
     and lower(coalesce(u.email, '')) not in ('mdshihabshak62@gmail.com', 'mdshihabshak5@gmail.com');
  get diagnostics v_count = row_count;

  return jsonb_build_object('ok', true, 'deleted', v_count);
end;
$$;

create or replace function public.admin_delete_visit(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_count int := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  delete from public.visitor_visits where id = p_id;
  get diagnostics v_count = row_count;

  return jsonb_build_object('ok', true, 'deleted', v_count);
end;
$$;

create or replace function public.admin_clear_visits()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_count int := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  -- "where true" is needed: Supabase blocks a DELETE without WHERE.
  delete from public.visitor_visits where true;
  get diagnostics v_count = row_count;

  return jsonb_build_object('ok', true, 'deleted', v_count);
end;
$$;

create or replace function public.admin_delete_log(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_count int := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  delete from public.admin_logs where id = p_id;
  get diagnostics v_count = row_count;

  return jsonb_build_object('ok', true, 'deleted', v_count);
end;
$$;

create or replace function public.admin_clear_logs()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_count int := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  -- "where true" is needed: Supabase blocks a DELETE without WHERE.
  delete from public.admin_logs where true;
  get diagnostics v_count = row_count;

  return jsonb_build_object('ok', true, 'deleted', v_count);
end;
$$;

revoke all on function public.admin_delete_user(uuid) from public, anon;
revoke all on function public.admin_clear_users() from public, anon;
revoke all on function public.admin_delete_visit(bigint) from public, anon;
revoke all on function public.admin_clear_visits() from public, anon;
revoke all on function public.admin_delete_log(bigint) from public, anon;
revoke all on function public.admin_clear_logs() from public, anon;
grant execute on function public.admin_delete_user(uuid) to authenticated;
grant execute on function public.admin_clear_users() to authenticated;
grant execute on function public.admin_delete_visit(bigint) to authenticated;
grant execute on function public.admin_clear_visits() to authenticated;
grant execute on function public.admin_delete_log(bigint) to authenticated;
grant execute on function public.admin_clear_logs() to authenticated;

notify pgrst, 'reload schema';
