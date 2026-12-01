-- 2026-12-01, LIVE security hotfix; executed on Supabase LIVE snqsxlyhontaepembaic.
-- Legacy Player PWA still calls cc_player_email_eligible_v1 before OTP.
-- For compatibility return syntax validation only; never disclose whether an email belongs to a player.
-- Post-OTP authorization remains private.current_player_id()/team RLS/Player bootstrap.
CREATE OR REPLACE FUNCTION public.cc_player_email_eligible_v1(p_email text)
RETURNS boolean
LANGUAGE sql STABLE SECURITY INVOKER SET search_path TO ''
AS $function$
  SELECT length(btrim(coalesce(p_email,''))) BETWEEN 5 AND 254
     AND btrim(coalesce(p_email,'')) ~* '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
$function$;
GRANT EXECUTE ON FUNCTION public.cc_player_email_eligible_v1(text) TO anon, authenticated, service_role;
-- Future: remove deprecated endpoint after all installed Player PWAs drop the pre-login check.
