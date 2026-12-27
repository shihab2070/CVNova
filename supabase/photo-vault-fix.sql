-- ============================================================
-- CVNova — Photo vault fix
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again.
--
-- Fixes these errors in Admin panel -> Photo vault:
--   Preview / Download: "permission denied for function is_admin"
--   Delete: "Direct deletion from storage tables is not allowed.
--            Use the Storage API instead."
--
-- Why it happens:
-- 1. The private bucket read/delete policies run as the signed-in admin and
--    call public.is_admin(). A later run of setup.sql revokes EXECUTE on that
--    helper from authenticated, so the storage policy fails for a real admin.
-- 2. Supabase no longer allows DELETE on storage.objects from SQL. The admin
--    panel now removes the file with the Storage API first, then calls the
--    delete functions below to remove only the vault row.
-- ============================================================

grant usage on schema public to authenticated;
grant execute on function public.is_admin() to authenticated;

drop policy if exists "cv photo vault admin read" on storage.objects;
create policy "cv photo vault admin read" on storage.objects
  for select to authenticated
  using (bucket_id = 'cv-photos' and public.is_admin());

drop policy if exists "cv photo vault admin delete" on storage.objects;
create policy "cv photo vault admin delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'cv-photos' and public.is_admin());

-- Delete one vault row. The file is removed by the admin panel with the
-- Storage API before this function is called.
create or replace function public.admin_delete_photo_vault(p_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  delete from public.cv_photo_vault where id = p_id;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  return jsonb_build_object('ok', true);
end;
$$;

-- Clear every vault row. The files are removed by the admin panel with the
-- Storage API before this function is called.
create or replace function public.admin_clear_photo_vault()
returns jsonb
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_rows int := 0;
begin
  if not public.is_admin() then
    raise exception 'Admin only' using errcode = '42501';
  end if;

  -- "where true" is needed: Supabase blocks a DELETE without WHERE.
  delete from public.cv_photo_vault where true;
  get diagnostics v_rows = row_count;

  return jsonb_build_object('ok', true, 'rows', v_rows);
end;
$$;

revoke all on function public.admin_delete_photo_vault(bigint) from public, anon;
revoke all on function public.admin_clear_photo_vault() from public, anon;
grant execute on function public.admin_delete_photo_vault(bigint) to authenticated;
grant execute on function public.admin_clear_photo_vault() to authenticated;

notify pgrst, 'reload schema';
