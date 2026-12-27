-- ============================================================
-- CVNova — Photo vault permission fix
-- Run this once in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- Safe to run again.
--
-- Fixes this error in Admin panel -> Photo vault when you preview or
-- download a photo:
--   "Could not show the photo. permission denied for function is_admin"
--
-- Why it happens: the private bucket read/delete policies run as the
-- signed-in admin and call public.is_admin(). A later run of setup.sql
-- revokes EXECUTE on that helper from authenticated, so the storage
-- policy fails even for a real admin. This file gives the permission
-- back and re-creates the two admin policies.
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

notify pgrst, 'reload schema';
