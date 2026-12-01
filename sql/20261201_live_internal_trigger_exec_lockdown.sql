-- 2026-12-01, LIVE security hotfix; executed on Supabase LIVE snqsxlyhontaepembaic.
-- These trigger/event_trigger functions must not be callable directly by API roles.
-- Revoking EXECUTE does not remove existing trigger bindings.
REVOKE EXECUTE ON FUNCTION public.cc_capture_competition_standings_history_v1() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;
