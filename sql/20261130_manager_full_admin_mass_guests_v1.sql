-- Club Control Manager MGR: add mass.guests to full-admin permission allowlist.
-- No permissions are added or changed by this migration; only future saves accept mass.guests.
-- Preserve existing function behavior, ACL, and audit.
CREATE OR REPLACE FUNCTION public.cc_manager_admin_permissions_replace_v1(p_manager_id uuid, p_permissions jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
declare
  v_actor public.manager_accounts%rowtype;
  v_target public.manager_accounts%rowtype;
  v_item jsonb;
  v_module text;
  v_team uuid;
  v_view boolean;
  v_edit boolean;
  v_notify boolean;
  v_self_settings_edit boolean:=false;
  v_old jsonb;
  v_new jsonb;
  v_count integer:=0;
  v_allowed text[]:=array[
    'mass.overview','mass.trainings','mass.calendar','mass.athletes','mass.guests','mass.passes',
    'competition.overview','competition.trainings','competition.planning','competition.matches','competition.calendar',
    'competition.teams','competition.players','competition.fees','competition.competition',
    'settings'
  ];
begin
  perform private.cc_manager_require_any_v1('settings','edit');
  v_actor:=private.cc_manager_current_account_v1();

  select * into v_target from public.manager_accounts where id=p_manager_id for update;
  if not found then raise exception 'MANAGER_ACCOUNT_NOT_FOUND'; end if;
  if jsonb_typeof(coalesce(p_permissions,'[]'::jsonb))<>'array' then
    raise exception 'MANAGER_PERMISSIONS_INVALID';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'moduleKey',p.module_key,'teamId',p.team_id,'canView',p.can_view,'canEdit',p.can_edit,'canNotify',p.can_notify
  ) order by p.module_key,p.team_id nulls first),'[]'::jsonb)
  into v_old
  from public.manager_module_permissions p where p.manager_id=p_manager_id;

  -- Validation pass. No persistent row is changed until all entries validate.
  for v_item in select value from jsonb_array_elements(coalesce(p_permissions,'[]'::jsonb)) loop
    v_module:=trim(coalesce(v_item->>'moduleKey',''));
    if not (v_module=any(v_allowed)) then raise exception 'MANAGER_PERMISSION_MODULE_INVALID:%',v_module; end if;

    begin
      v_team:=nullif(trim(coalesce(v_item->>'teamId','')),'')::uuid;
    exception when invalid_text_representation then
      raise exception 'MANAGER_PERMISSION_TEAM_INVALID';
    end;

    if v_module='settings' or v_module like 'mass.%' then
      if v_team is not null then raise exception 'MANAGER_PERMISSION_TEAM_SCOPE_INVALID:%',v_module; end if;
    elsif v_module like 'competition.%' and v_team is not null then
      if not exists(select 1 from public.teams t where t.id=v_team) then
        raise exception 'MANAGER_PERMISSION_TEAM_NOT_FOUND';
      end if;
    end if;

    begin
      v_edit:=coalesce((v_item->>'canEdit')::boolean,false);
      v_notify:=coalesce((v_item->>'canNotify')::boolean,false);
      v_view:=coalesce((v_item->>'canView')::boolean,false) or v_edit or v_notify;
    exception when invalid_text_representation then
      raise exception 'MANAGER_PERMISSION_BOOLEAN_INVALID';
    end;

    if p_manager_id=v_actor.id and v_module='settings' and v_team is null and v_view and v_edit then
      v_self_settings_edit:=true;
    end if;
  end loop;

  if p_manager_id=v_actor.id and not v_self_settings_edit then
    raise exception 'MANAGER_SELF_SETTINGS_EDIT_REQUIRED';
  end if;

  delete from public.manager_module_permissions where manager_id=p_manager_id;

  -- Insert pass. Any unexpected error rolls the complete function transaction back.
  for v_item in select value from jsonb_array_elements(coalesce(p_permissions,'[]'::jsonb)) loop
    v_module:=trim(coalesce(v_item->>'moduleKey',''));
    v_team:=nullif(trim(coalesce(v_item->>'teamId','')),'')::uuid;
    v_edit:=coalesce((v_item->>'canEdit')::boolean,false);
    v_notify:=coalesce((v_item->>'canNotify')::boolean,false);
    v_view:=coalesce((v_item->>'canView')::boolean,false) or v_edit or v_notify;

    if v_view or v_edit or v_notify then
      insert into public.manager_module_permissions(manager_id,module_key,team_id,can_view,can_edit,can_notify)
      values(p_manager_id,v_module,v_team,v_view,v_edit,v_notify)
      on conflict do nothing;
      if found then v_count:=v_count+1; end if;
    end if;
  end loop;

  select coalesce(jsonb_agg(jsonb_build_object(
    'moduleKey',p.module_key,'teamId',p.team_id,'canView',p.can_view,'canEdit',p.can_edit,'canNotify',p.can_notify
  ) order by p.module_key,p.team_id nulls first),'[]'::jsonb)
  into v_new
  from public.manager_module_permissions p where p.manager_id=p_manager_id;

  insert into public.audit_log(actor_user_id,action,entity_type,entity_id,old_data,new_data)
  values(auth.uid(),'manager_permissions_replace','manager_account',p_manager_id::text,v_old,v_new);

  return jsonb_build_object('ok',true,'managerId',p_manager_id,'permissionRows',v_count,'permissions',v_new);
end
$function$

