-- CC Player Finance: BEAC competition-pass refresh, scoped to one explicitly granted team.
-- Never touches mass passes, coach fees, license fees, or locked manual overrides.
-- Uses existing BEAC raw pass source; records every changed fee in the shared audit.
create or replace function public.cc_player_finance_editor_refresh_passes_v1(
  p_team_id uuid,
  p_season text default '2026/27'
)
returns jsonb language plpgsql security definer set search_path = ''
as $function$
declare
  v_actor text;
  v_row record;
  v_existing public.cc_player_fee_meta_v2382%rowtype;
  v_old jsonb;
  v_new jsonb;
  v_present boolean;
  v_amount integer;
  v_imported integer := 0;
  v_inserted integer := 0;
  v_updated integer := 0;
  v_unchanged integer := 0;
  v_locked integer := 0;
begin
  if auth.uid() is null or not private.cc_player_finance_editor_can_v1(p_team_id) then
    raise exception 'FINANCE_EDITOR_NOT_ALLOWED' using errcode='42501';
  end if;
  if p_season is null or p_season !~ '^[0-9]{4}/[0-9]{2}$'
    or not exists (select 1 from public.teams t where t.id=p_team_id and t.active and t.season=p_season) then
    raise exception 'INVALID_TEAM_SEASON' using errcode='22023';
  end if;
  select lower(u.email::text) into v_actor from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null;
  if v_actor is null then raise exception 'AUTH_REQUIRED' using errcode='42501';end if;

  for v_row in
    with candidates as (
      select p.id as player_id, lower(p.email::text) as player_email,
        trim(mp.valid_month) as period_key, mp.pass_number, mp.purchase_date,
        private.cc_beac_raw_price_huf_v1(coalesce(mp.raw_row,'{}'::jsonb)) as raw_price_huf,
        row_number() over (
          partition by p.id,trim(mp.valid_month)
          order by mp.purchase_date desc nulls last,mp.updated_at desc nulls last,mp.pass_number desc
        ) as rn
      from public.mass_passes mp
      join public.players p on lower(trim(p.email::text))=lower(trim(mp.email)) and p.active
      where coalesce(trim(mp.email),'')<>''
        and trim(coalesce(mp.valid_month,'')) ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'
        and (coalesce(trim(mp.season),'')='' or trim(mp.season)=p_season)
        and private.cc_beac_is_competition_pass_v1(mp.product,mp.pass_group)
        and exists (
          select 1 from public.team_memberships tm
          where tm.player_id=p.id and tm.team_id=p_team_id and tm.active
        )
    )
    select * from candidates where rn=1 order by player_id,period_key
  loop
    v_imported:=v_imported+1;
    select * into v_existing
    from public.cc_player_fee_meta_v2382 m
    where m.player_id=v_row.player_id::text and m.fee_type='beac_pass'
      and m.period_key=v_row.period_key and m.season=p_season
    for update;
    v_present:=found;
    if v_present and v_existing.override_active is true
      and coalesce(v_existing.note,'') not like 'AUTO_BEAC_IMPORT%'
      and coalesce(v_existing.note,'') not like 'AUTO_BEAC_RECONCILE%' then
      v_locked:=v_locked+1;
      continue;
    end if;
    v_amount:=coalesce(v_row.raw_price_huf,case when v_present then v_existing.amount_huf else null end);
    if v_present and v_existing.status='paid'
      and v_existing.payment_method='online' and v_existing.override_active is false
      and v_existing.amount_huf is not distinct from v_amount
      and v_existing.paid_at is not distinct from coalesce(v_row.purchase_date,v_existing.paid_at)
      and coalesce(v_existing.note,'') like 'AUTO_BEAC_RECONCILE_PLAYER_V1%' then
      v_unchanged:=v_unchanged+1;
      continue;
    end if;
    v_old:=case when v_present then to_jsonb(v_existing) else null end;
    insert into public.cc_player_fee_meta_v2382(
      player_id,player_email,fee_type,period_key,season,status,payment_method,
      override_active,amount_huf,paid_at,paid_to,note,updated_by,updated_at
    ) values (
      v_row.player_id::text,v_row.player_email,'beac_pass',v_row.period_key,p_season,
      'paid','online',false,v_amount,coalesce(v_row.purchase_date,now()),'',
      'AUTO_BEAC_RECONCILE_PLAYER_V1 · '||coalesce(v_row.pass_number,''),v_actor,now()
    ) on conflict(player_id,fee_type,period_key,season) do update set
      player_email=excluded.player_email,
      status=excluded.status,
      payment_method=excluded.payment_method,
      override_active=false,
      amount_huf=excluded.amount_huf,
      paid_at=excluded.paid_at,
      paid_to='',
      note=excluded.note,
      updated_by=excluded.updated_by,
      updated_at=now()
    where not (
      public.cc_player_fee_meta_v2382.override_active is true
      and coalesce(public.cc_player_fee_meta_v2382.note,'') not like 'AUTO_BEAC_IMPORT%'
      and coalesce(public.cc_player_fee_meta_v2382.note,'') not like 'AUTO_BEAC_RECONCILE%'
    );
    if not found then
      v_locked:=v_locked+1;
      continue;
    end if;
    select to_jsonb(m) into v_new from public.cc_player_fee_meta_v2382 m
    where m.player_id=v_row.player_id::text and m.fee_type='beac_pass'
      and m.period_key=v_row.period_key and m.season=p_season;
    if v_old is distinct from v_new then
      insert into public.cc_player_fee_audit_v2382(
        player_id,player_email,fee_type,period_key,season,action,old_state,new_state,actor_email
      ) values (
        v_row.player_id::text,v_row.player_email,'beac_pass',v_row.period_key,p_season,
        case when v_old is null then 'auto_beac_reconcile_player_create' else 'auto_beac_reconcile_player_update' end,
        v_old,v_new,v_actor
      );
      if v_old is null then v_inserted:=v_inserted+1; else v_updated:=v_updated+1; end if;
    else
      v_unchanged:=v_unchanged+1;
    end if;
  end loop;
  return jsonb_build_object(
    'ok',true,'teamId',p_team_id,'season',p_season,'competitionImportRows',v_imported,
    'inserted',v_inserted,'updated',v_updated,'unchanged',v_unchanged,'lockedManualPreserved',v_locked
  );
end;
$function$;
revoke all on function public.cc_player_finance_editor_refresh_passes_v1(uuid,text) from public,anon,authenticated;
grant execute on function public.cc_player_finance_editor_refresh_passes_v1(uuid,text) to authenticated;
