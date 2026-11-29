-- CC Player Finance Editor — scoped, audited, opt-in. 2026-11-29.
-- Permissions are keyed to Supabase Auth UUID and explicit active team UUIDs, never client email flags.
create table if not exists private.cc_player_finance_editor_grants_v1 (
  auth_user_id uuid not null references auth.users(id) on delete cascade,
  team_id uuid not null references public.teams(id) on delete cascade,
  granted_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  primary key (auth_user_id,team_id)
);
revoke all on private.cc_player_finance_editor_grants_v1 from public, anon, authenticated;
alter table private.cc_player_finance_editor_grants_v1 enable row level security;

create or replace function private.cc_player_finance_editor_can_v1(p_team_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select auth.uid() is not null and p_team_id is not null and exists (
    select 1 from private.cc_player_finance_editor_grants_v1 g
    join public.teams t on t.id=g.team_id and t.active
    join public.players p on p.auth_user_id=g.auth_user_id and p.active
    where g.auth_user_id=auth.uid() and g.team_id=p_team_id
  );
$$;
revoke all on function private.cc_player_finance_editor_can_v1(uuid) from public,anon,authenticated;

create or replace function public.cc_player_finance_editor_access_v1()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('teamId',t.id,'teamName',t.name,'season',t.season) order by t.name)
    from private.cc_player_finance_editor_grants_v1 g
    join public.teams t on t.id=g.team_id and t.active
    where g.auth_user_id=auth.uid()
      and exists (select 1 from public.players p where p.auth_user_id=auth.uid() and p.active)
  ),'[]'::jsonb);
end
$$;
revoke all on function public.cc_player_finance_editor_access_v1() from public,anon;
grant execute on function public.cc_player_finance_editor_access_v1() to authenticated;

create or replace function public.cc_player_finance_editor_matrix_v1(p_team_id uuid,p_season text default '2026/27')
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_players jsonb;v_fees jsonb;v_meta jsonb;
begin
 if not private.cc_player_finance_editor_can_v1(p_team_id) then raise exception 'FINANCE_EDITOR_NOT_ALLOWED' using errcode='42501'; end if;
 if p_season is null or length(p_season)>12 then raise exception 'SEASON_INVALID' using errcode='22023';end if;
 select coalesce(jsonb_agg(jsonb_build_object('playerId',p.id,'name',p.name,'email',p.email,'teamId',t.id,'teamName',t.name) order by p.name),'[]'::jsonb)
 into v_players from public.players p
 join public.team_memberships tm on tm.player_id=p.id and tm.active=true and tm.team_id=p_team_id
 join public.teams t on t.id=tm.team_id
 where p.active=true;
 select coalesce(jsonb_agg(jsonb_build_object('playerId',f.player_id,'periodKey',f.period_key,'feeType',f.fee_type,'status',f.status,'amountHuf',f.amount_huf,'paidAt',f.paid_at,'note',f.note,'source',f.source)),'[]'::jsonb)
 into v_fees from public.player_fees f where f.archived_at is null and (f.season is null or f.season=p_season)
 and exists(select 1 from public.players p join public.team_memberships tm on tm.player_id=p.id and tm.active=true and tm.team_id=p_team_id where p.id::text=f.player_id);
 select coalesce(jsonb_agg(jsonb_build_object('playerId',m.player_id,'feeType',m.fee_type,'periodKey',m.period_key,'season',m.season,'status',m.status,'paymentMethod',m.payment_method,'overrideActive',m.override_active,'amountHuf',m.amount_huf,'paidAt',m.paid_at,'paidTo',m.paid_to,'note',m.note,'updatedBy',m.updated_by,'updatedAt',m.updated_at)),'[]'::jsonb)
 into v_meta from public.cc_player_fee_meta_v2382 m where m.season=p_season
 and exists(select 1 from public.players p join public.team_memberships tm on tm.player_id=p.id and tm.active=true and tm.team_id=p_team_id where p.id::text=m.player_id);
 return jsonb_build_object('ok',true,'teamId',p_team_id,'players',v_players,'fees',v_fees,'meta',v_meta);
end
$$;
revoke all on function public.cc_player_finance_editor_matrix_v1(uuid,text) from public,anon;
grant execute on function public.cc_player_finance_editor_matrix_v1(uuid,text) to authenticated;

create or replace function public.cc_player_finance_editor_save_v1(
 p_team_id uuid,p_player_id uuid,p_fee_type text,p_period_key text,p_season text,
 p_status text,p_payment_method text,p_amount_huf integer,p_paid_at timestamptz,
 p_paid_to text,p_note text,p_override_active boolean default true
) returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_email text;v_actor text;v_old jsonb;v_new jsonb;
begin
 if not private.cc_player_finance_editor_can_v1(p_team_id) then raise exception 'FINANCE_EDITOR_NOT_ALLOWED' using errcode='42501'; end if;
 select p.email::text into v_email from public.players p
 join public.team_memberships tm on tm.player_id=p.id and tm.active and tm.team_id=p_team_id
 where p.id=p_player_id and p.active limit 1;
 if v_email is null then raise exception 'PLAYER_TEAM_NOT_ALLOWED' using errcode='42501'; end if;
 if p_fee_type is null or p_fee_type not in ('beac_pass','coach_fee','permission_fee','jersey_fee','team_fee','other')
 or p_status is null or p_status not in ('due','paid','waived','prior_paid')
 or p_payment_method is null or p_payment_method not in ('','online','cash','revolut','transfer','other','previous_season')
 or p_season is null or length(p_season)>12
 or coalesce(p_period_key,'') !~ '^([0-9]{4}-(0[1-9]|1[0-2]))?$'
 or (p_amount_huf is not null and (p_amount_huf<0 or p_amount_huf>10000000))
 or coalesce(length(p_note),0)>500 or coalesce(length(p_paid_to),0)>100
 then raise exception 'FINANCE_VALUE_INVALID' using errcode='22023'; end if;
 select email::text into v_actor from auth.users where id=auth.uid();
 if v_actor is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
 select to_jsonb(m) into v_old from public.cc_player_fee_meta_v2382 m
 where m.player_id=p_player_id::text and m.fee_type=p_fee_type
 and m.period_key=coalesce(p_period_key,'') and m.season=p_season for update;
 insert into public.cc_player_fee_meta_v2382(
   player_id,player_email,fee_type,period_key,season,status,payment_method,override_active,amount_huf,paid_at,paid_to,note,updated_by,updated_at
 ) values(
   p_player_id::text,lower(v_email),p_fee_type,coalesce(p_period_key,''),p_season,p_status,
   coalesce(p_payment_method,''),coalesce(p_override_active,true),p_amount_huf,p_paid_at,coalesce(p_paid_to,''),coalesce(p_note,''),lower(v_actor),now()
 ) on conflict(player_id,fee_type,period_key,season) do update set
   player_email=excluded.player_email,status=excluded.status,payment_method=excluded.payment_method,
   override_active=excluded.override_active,amount_huf=excluded.amount_huf,paid_at=excluded.paid_at,
   paid_to=excluded.paid_to,note=excluded.note,updated_by=excluded.updated_by,updated_at=now();
 select to_jsonb(m) into v_new from public.cc_player_fee_meta_v2382 m
 where m.player_id=p_player_id::text and m.fee_type=p_fee_type
 and m.period_key=coalesce(p_period_key,'') and m.season=p_season;
 if v_old is distinct from v_new then
  insert into public.cc_player_fee_audit_v2382(
    player_id,player_email,fee_type,period_key,season,action,old_state,new_state,actor_email
  ) values (p_player_id::text,lower(v_email),p_fee_type,coalesce(p_period_key,''),p_season,
    case when v_old is null then 'create' else 'update' end,v_old,v_new,lower(v_actor));
 end if;
 return jsonb_build_object('ok',true,'row',v_new);
end
$$;
revoke all on function public.cc_player_finance_editor_save_v1(uuid,uuid,text,text,text,text,text,integer,timestamptz,text,text,boolean) from public,anon;
grant execute on function public.cc_player_finance_editor_save_v1(uuid,uuid,text,text,text,text,text,integer,timestamptz,text,text,boolean) to authenticated;

create or replace function public.cc_manager_finance_editor_grants_get_v1()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
 if not private.cc_manager_can_v1('settings','edit',null) then raise exception 'MANAGER_NOT_ALLOWED' using errcode='42501'; end if;
 return coalesce((
 select jsonb_agg(jsonb_build_object('email',u.email,'authUserId',g.auth_user_id,'teamId',g.team_id,'teamName',t.name) order by u.email,t.name)
 from private.cc_player_finance_editor_grants_v1 g join auth.users u on u.id=g.auth_user_id
 join public.teams t on t.id=g.team_id
 ),'[]'::jsonb);
end
$$;
revoke all on function public.cc_manager_finance_editor_grants_get_v1() from public,anon;
grant execute on function public.cc_manager_finance_editor_grants_get_v1() to authenticated;

create or replace function public.cc_manager_finance_editor_grants_set_v1(p_email text,p_team_ids uuid[])
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_user uuid;v_teams uuid[];v_old jsonb;v_new jsonb;v_actor text;
begin
 if not private.cc_manager_can_v1('settings','edit',null) then raise exception 'MANAGER_NOT_ALLOWED' using errcode='42501'; end if;
 if p_email is null or length(p_email)>254 or p_team_ids is null or cardinality(p_team_ids)>30 then
   raise exception 'GRANT_INPUT_INVALID' using errcode='22023';
 end if;
 select u.id into v_user from auth.users u
 join public.players p on p.auth_user_id=u.id and p.active
 where lower(u.email)=lower(trim(p_email)) limit 1;
 if v_user is null then raise exception 'ACTIVE_PLAYER_ACCOUNT_NOT_FOUND' using errcode='22023'; end if;
 select coalesce(array_agg(distinct t.id),'{}'::uuid[]) into v_teams
 from public.teams t where t.active and t.id=any(p_team_ids);
 if cardinality(v_teams)<>cardinality(array(select distinct unnest(p_team_ids))) then
  raise exception 'INVALID_TEAM_SCOPE' using errcode='22023';
 end if;
 select coalesce(jsonb_agg(team_id order by team_id),'[]'::jsonb) into v_old
 from private.cc_player_finance_editor_grants_v1 where auth_user_id=v_user;
 delete from private.cc_player_finance_editor_grants_v1 where auth_user_id=v_user;
 insert into private.cc_player_finance_editor_grants_v1(auth_user_id,team_id,granted_by)
 select v_user,id,auth.uid() from unnest(v_teams) id;
 select coalesce(jsonb_agg(team_id order by team_id),'[]'::jsonb) into v_new
 from private.cc_player_finance_editor_grants_v1 where auth_user_id=v_user;
 if v_old is distinct from v_new then
   select email::text into v_actor from auth.users where id=auth.uid();
   insert into public.audit_log(actor_user_id,action,entity_type,entity_id,old_data,new_data)
   values(auth.uid(),'finance_editor_access_change','player_finance_editor_access',v_user::text,
    jsonb_build_object('teamIds',v_old),jsonb_build_object('teamIds',v_new,'managerEmail',v_actor));
 end if;
 return jsonb_build_object('ok',true,'email',lower(trim(p_email)),'teamIds',to_jsonb(v_teams));
end
$$;
revoke all on function public.cc_manager_finance_editor_grants_set_v1(text,uuid[]) from public,anon;
grant execute on function public.cc_manager_finance_editor_grants_set_v1(text,uuid[]) to authenticated;

 or (p_amount_huf is not null and (p_amount_huf<0 or p_amount_huf>10000000))
 or coalesce(length(p_note),0)>500 or coalesce(length(p_paid_to),0)>100
 then raise exception 'FINANCE_VALUE_INVALID' using errcode='22023'; end if;
 select email::text into v_actor from auth.users where id=auth.uid();
 if v_actor is null then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
 select to_jsonb(m) into v_old from public.cc_player_fee_meta_v2382 m
 where m.player_id=p_player_id::text and m.fee_type=p_fee_type
 and m.period_key=coalesce(p_period_key,'') and m.season=p_season for update;
 insert into public.cc_player_fee_meta_v2382(
   player_id,player_email,fee_type,period_key,season,status,payment_method,override_active,amount_huf,paid_at,paid_to,note,updated_by,updated_at
 ) values(
   p_player_id::text,lower(v_email),p_fee_type,coalesce(p_period_key,''),p_season,p_status,
   coalesce(p_payment_method,''),coalesce(p_override_active,true),p_amount_huf,p_paid_at,coalesce(p_paid_to,''),coalesce(p_note,''),lower(v_actor),now()
 ) on conflict(player_id,fee_type,period_key,season) do update set
   player_email=excluded.player_email,status=excluded.status,payment_method=excluded.payment_method,
   override_active=excluded.override_active,amount_huf=excluded.amount_huf,paid_at=excluded.paid_at,
   paid_to=excluded.paid_to,note=excluded.note,updated_by=excluded.updated_by,updated_at=now();
 select to_jsonb(m) into v_new from public.cc_player_fee_meta_v2382 m
 where m.player_id=p_player_id::text and m.fee_type=p_fee_type
 and m.period_key=coalesce(p_period_key,'') and m.season=p_season;
 if v_old is distinct from v_new then
  insert into public.cc_player_fee_audit_v2382(
    player_id,player_email,fee_type,period_key,season,action,old_state,new_state,actor_email
  ) values (p_player_id::text,lower(v_email),p_fee_type,coalesce(p_period_key,''),p_season,
    case when v_old is null then 'create' else 'update' end,v_old,v_new,lower(v_actor));
 end if;
 return jsonb_build_object('ok',true,'row',v_new);
end
$$;
revoke all on function public.cc_player_finance_editor_save_v1(uuid,uuid,text,text,text,text,text,integer,timestamptz,text,text,boolean) from public,anon;
grant execute on function public.cc_player_finance_editor_save_v1(uuid,uuid,text,text,text,text,text,integer,timestamptz,text,text,boolean) to authenticated;

create or replace function public.cc_manager_finance_editor_grants_get_v1()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
begin
 if not private.cc_manager_can_v1('settings','edit',null) then raise exception 'MANAGER_NOT_ALLOWED' using errcode='42501'; end if;
 return coalesce((
 select jsonb_agg(jsonb_build_object('email',u.email,'authUserId',g.auth_user_id,'teamId',g.team_id,'teamName',t.name) order by u.email,t.name)
 from private.cc_player_finance_editor_grants_v1 g join auth.users u on u.id=g.auth_user_id
 join public.teams t on t.id=g.team_id
 ),'[]'::jsonb);
end
$$;
revoke all on function public.cc_manager_finance_editor_grants_get_v1() from public,anon;
grant execute on function public.cc_manager_finance_editor_grants_get_v1() to authenticated;

create or replace function public.cc_manager_finance_editor_grants_set_v1(p_email text,p_team_ids uuid[])
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_user uuid;v_teams uuid[];v_old jsonb;v_new jsonb;v_actor text;
begin
 if not private.cc_manager_can_v1('settings','edit',null) then raise exception 'MANAGER_NOT_ALLOWED' using errcode='42501'; end if;
 if p_email is null or length(p_email)>254 or p_team_ids is null or cardinality(p_team_ids)>30 then
   raise exception 'GRANT_INPUT_INVALID' using errcode='22023';
 end if;
 select u.id into v_user from auth.users u
 join public.players p on p.auth_user_id=u.id and p.active
 where lower(u.email)=lower(trim(p_email)) limit 1;
 if v_user is null then raise exception 'ACTIVE_PLAYER_ACCOUNT_NOT_FOUND' using errcode='22023'; end if;
 select coalesce(array_agg(distinct t.id),'{}'::uuid[]) into v_teams
 from public.teams t where t.active and t.id=any(p_team_ids);
 if cardinality(v_teams)<>cardinality(array(select distinct unnest(p_team_ids))) then
  raise exception 'INVALID_TEAM_SCOPE' using errcode='22023';
 end if;
 select coalesce(jsonb_agg(team_id order by team_id),'[]'::jsonb) into v_old
 from private.cc_player_finance_editor_grants_v1 where auth_user_id=v_user;
 delete from private.cc_player_finance_editor_grants_v1 where auth_user_id=v_user;
 insert into private.cc_player_finance_editor_grants_v1(auth_user_id,team_id,granted_by)
 select v_user,id,auth.uid() from unnest(v_teams) id;
 select coalesce(jsonb_agg(team_id order by team_id),'[]'::jsonb) into v_new
 from private.cc_player_finance_editor_grants_v1 where auth_user_id=v_user;
 if v_old is distinct from v_new then
   select email::text into v_actor from auth.users where id=auth.uid();
   insert into public.audit_log(actor_user_id,action,entity_type,entity_id,old_data,new_data)
   values(auth.uid(),'finance_editor_access_change','player_finance_editor_access',v_user::text,
    jsonb_build_object('teamIds',v_old),jsonb_build_object('teamIds',v_new,'managerEmail',v_actor));
 end if;
 return jsonb_build_object('ok',true,'email',lower(trim(p_email)),'teamIds',to_jsonb(v_teams));
end
$$;
revoke all on function public.cc_manager_finance_editor_grants_set_v1(text,uuid[]) from public,anon;
grant execute on function public.cc_manager_finance_editor_grants_set_v1(text,uuid[]) to authenticated;
