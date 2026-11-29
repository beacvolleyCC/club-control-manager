-- Emergency reversible access shutdown, no financial data destruction.
-- Keep existing finance overrides and audit history untouched.
begin;
revoke execute on function public.cc_player_finance_editor_access_v1() from authenticated;
revoke execute on function public.cc_player_finance_editor_matrix_v1(uuid,text) from authenticated;
revoke execute on function public.cc_player_finance_editor_save_v1(uuid,uuid,text,text,text,text,text,integer,timestamptz,text,text,boolean) from authenticated;
commit;
-- For normal per-person rollback, Manager Settings -> Player pénzügyi rögzítés -> Hozzáférés visszavonása.
-- To reenable after QA: GRANT EXECUTE ... TO authenticated for these 3 functions.
