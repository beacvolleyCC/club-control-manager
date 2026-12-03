-- Club Control finance audit: filtered read-only history for Manager and player profile, 2026-12-03.
-- Preserves cc_manager_finance_audit_page_v1 for older installed PWAs.
create or replace function public.cc_manager_finance_audit_search_v1(
 p_limit integer default 100,
 p_offset integer default 0,
 p_month text default null,
 p_email text default null,
 p_player_id text default null,
 p_fee_type text default null,
 p_period_key text default null
)
returns jsonb
language plpgsql
stable security definer
set search_path to ''
as $function$
declare
 v_limit integer:=greatest(1,least(coalesce(p_limit,100),150));
 v_offset integer:=greatest(0,least(coalesce(p_offset,0),100000));
 v_month text:=nullif(btrim(coalesce(p_month,'')),'');
 v_email text:=nullif(lower(btrim(coalesce(p_email,''))),'');
 v_player text:=nullif(btrim(coalesce(p_player_id,'')),'');
 v_type text:=nullif(btrim(coalesce(p_fee_type,'')),'');
 v_period text:=p_period_key;
 v_result jsonb;
begin
 if auth.uid() is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
 if not private.cc_manager_can_v1('competition.fees','view',null) then
   raise exception 'MANAGER_NOT_ALLOWED' using errcode='42501';
 end if;
 if v_month is not null and v_month !~ '^[0-9]{4}-(0[1-9]|1[0-2])$' then
   raise exception 'INVALID_AUDIT_MONTH' using errcode='22023';
 end if;
 if length(coalesce(v_email,''))>254 or length(coalesce(v_player,''))>150 or
    length(coalesce(v_type,''))>100 or length(coalesce(v_period,''))>30 then
   raise exception 'INVALID_AUDIT_FILTER' using errcode='22023';
 end if;
 with all_rows as (
   select a.created_at, 'fee:'||a.id::text as row_key,
     a.player_id::text as player_id, a.player_email::text as email,
     a.fee_type::text as fee_type, coalesce(a.period_key::text,'') as period_key,
     jsonb_build_object(
       'id','fee:'||a.id::text,'playerId',a.player_id,'playerEmail',a.player_email,
       'feeType',a.fee_type,'periodKey',a.period_key,'season',a.season,
       'action',a.action,'entityType','player_finance','entityId',a.player_id,
       'oldState',a.old_state,'newState',a.new_state,
       'actorEmail',a.actor_email,'createdAt',a.created_at
     ) as item
   from public.cc_player_fee_audit_v2382 a
   union all
   select l.created_at,'audit:'||l.id::text,
     case when l.entity_type='team_equipment' then coalesce(l.entity_id,'') else '' end,
     case when l.entity_type='team_equipment' then coalesce(p.email::text,'') else '' end,
     case when l.entity_type='team_equipment' then 'equipment' else 'finance_settings' end,
     ''::text,
     jsonb_build_object(
       'id','audit:'||l.id::text,
       'playerId',case when l.entity_type='team_equipment' then coalesce(l.entity_id,'') else '' end,
       'playerEmail',case when l.entity_type='team_equipment' then coalesce(p.email::text,'') else '' end,
       'feeType',case when l.entity_type='team_equipment' then 'equipment' else 'finance_settings' end,
       'periodKey','',
       'season',coalesce(l.new_data->>'season',l.old_data->>'season',
         case when l.entity_type='finance_settings' then l.entity_id else '' end,''),
       'action',l.action,'entityType',l.entity_type,'entityId',l.entity_id,
       'oldState',l.old_data,
       'newState',coalesce(l.new_data,'{}'::jsonb)-'managerEmail',
       'actorEmail',coalesce(l.new_data->>'managerEmail',''),
       'createdAt',l.created_at
     )
   from public.audit_log l
   left join public.players p on p.id::text=l.entity_id
   where l.action in ('finance_settings_update','finance_team_settings_update','equipment_update')
 ), filtered as (
   select created_at,row_key,item
   from all_rows
   where (v_month is null or to_char(created_at at time zone 'Europe/Budapest','YYYY-MM')=v_month)
     and (v_email is null or position(v_email in lower(coalesce(email,'')))>0)
     and (v_player is null or player_id=v_player)
     and (v_type is null or fee_type=v_type)
     and (v_period is null or period_key=v_period)
 ), audit_page as (
   select created_at,row_key,item from filtered
   order by created_at desc,row_key desc
   limit v_limit offset v_offset
 )
 select jsonb_build_object(
   'items',coalesce((select jsonb_agg(item order by created_at desc,row_key desc) from audit_page),'[]'::jsonb),
   'total',(select count(*)::integer from filtered),
   'limit',v_limit,'offset',v_offset
 ) into v_result;
 return v_result;
end $function$;

revoke all on function public.cc_manager_finance_audit_search_v1(integer,integer,text,text,text,text,text) from public, anon;
grant execute on function public.cc_manager_finance_audit_search_v1(integer,integer,text,text,text,text,text) to authenticated, service_role;
