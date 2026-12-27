-- CVNova: restrict premium package administration to signed-in sessions.
-- The function performs its own is_admin() authorization check.
REVOKE EXECUTE ON FUNCTION public.admin_update_premium_package(text, integer, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_premium_package(text, integer, boolean) TO authenticated;

-- Support lookups and deletes by the referencing user.
CREATE INDEX IF NOT EXISTS cv_photo_vault_user_id_idx
  ON public.cv_photo_vault (user_id);
