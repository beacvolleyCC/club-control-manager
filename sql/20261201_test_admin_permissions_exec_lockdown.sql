-- 2026-12-01, TEST-only security hotfix; executed on Supabase TEST szzoubvhlwnojtzqjebc.
-- Removes anon/PUBLIC execute, retaining authorized Manager role and service administration.
REVOKE EXECUTE ON FUNCTION public.cc_manager_admin_permissions_replace_v1(uuid,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cc_manager_admin_permissions_replace_v1(uuid,jsonb) TO authenticated, service_role;
