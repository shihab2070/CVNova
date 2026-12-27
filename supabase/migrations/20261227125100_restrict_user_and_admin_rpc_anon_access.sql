-- CVNova: keep privileged/user-scoped RPCs unavailable to anonymous callers.
-- Admin functions retain their internal public.is_admin() checks.
-- User-specific functions retain their auth.uid() ownership checks.
REVOKE EXECUTE ON FUNCTION public.admin_decide_premium_request(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_decide_premium_request(uuid, text, text) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.admin_grant_premium(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_grant_premium(uuid, text) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.admin_list_premium_packages() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_premium_packages() TO authenticated;

REVOKE EXECUTE ON FUNCTION public.admin_list_premium_requests(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_premium_requests(text) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.admin_list_users() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_users() TO authenticated;

REVOKE EXECUTE ON FUNCTION public.admin_set_free_cv_credits(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_free_cv_credits(uuid, integer) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.get_my_premium_request(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_premium_request(uuid) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.request_premium(text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_premium(text, text, text) TO authenticated;
