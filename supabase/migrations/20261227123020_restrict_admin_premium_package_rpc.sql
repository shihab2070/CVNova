-- CVNova: restrict premium package administration to signed-in sessions.
-- The function performs its own is_admin() authorization check.
REVOKE EXECUTE ON FUNCTION public.admin_update_premium_package(text, integer, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_premium_package(text, integer, boolean) TO authenticated;
