-- Enable public registration for newly created community events. Keep regular event checks unchanged.
CREATE OR REPLACE FUNCTION public.cc_manager_mass_event_save_v1(p_event_id text, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
declare v_manager_id uuid;v_actor text;v_workbook text;v_result jsonb;v_session text:=upper(trim(coalesce(p_payload->>'sessionType','TÖMEGSPORT')));
  v_community jsonb; v_old_community jsonb; v_saved_id text; v_old public.mass_events%rowtype;
begin
  v_manager_id:=private.cc_manager_require_any_v1('mass.trainings','edit');select email into v_actor from public.manager_accounts where id=v_manager_id;
  if v_session='VERSENYSPORT' then raise exception 'MASS_EVENT_WRONG_SCOPE'; end if;
  v_workbook:=private.cc_manager_mass_workbook_v1(nullif(trim(coalesce(p_event_id,'')),''),null);
  IF nullif(trim(coalesce(p_event_id,'')),'') IS NOT NULL THEN
    SELECT * INTO v_old FROM public.mass_events WHERE id=trim(p_event_id) AND source_workbook_id=v_workbook FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'EVENT_NOT_FOUND'; END IF;
    v_old_community:=nullif(v_old.legacy_row->'ccCommunityEvent','null'::jsonb);
    IF v_old_community IS NOT NULL AND NOT (p_payload ? 'communityEvent') THEN RAISE EXCEPTION 'COMMUNITY_EVENT_UPDATE_CLIENT_REQUIRED'; END IF;
  END IF;
  v_community:=nullif(p_payload->'communityEvent','null'::jsonb);
  IF v_community IS NOT NULL THEN
    IF jsonb_typeof(v_community)<>'object' OR coalesce(v_community->>'policy','') NOT IN ('CURRENT_MONTH','PASS_SINCE','OPEN')
       OR v_session<>'TÖMEGSPORT' OR length(btrim(coalesce(p_payload->>'level',''))) NOT BETWEEN 1 AND 100
       OR nullif(p_payload->>'seriesId','') IS NOT NULL OR nullif(p_payload->>'recurrenceRule','') IS NOT NULL
       OR nullif(v_old.series_id,'') IS NOT NULL THEN
      RAISE EXCEPTION 'COMMUNITY_EVENT_INVALID';
    END IF;
    IF v_community->>'policy'='PASS_SINCE' THEN
      IF coalesce(v_community->>'since','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' OR (v_community->>'since')::date > (p_payload->>'eventDate')::date THEN
        RAISE EXCEPTION 'COMMUNITY_EVENT_START_INVALID';
      END IF;
    END IF;
    v_community:=jsonb_build_object('policy',v_community->>'policy','since',CASE WHEN v_community->>'policy'='PASS_SINCE' THEN v_community->>'since' ELSE NULL END);
    -- New community events use the normal public registration path.
    IF v_old.id IS NULL THEN
      p_payload:=p_payload||jsonb_build_object('publicRegistrationActive',true);
    END IF;
  END IF;
  IF v_community IS DISTINCT FROM v_old_community AND v_old.id IS NOT NULL AND (
    EXISTS(SELECT 1 FROM public.mass_bookings b WHERE b.source_workbook_id=v_workbook AND b.event_id=v_old.id)
    OR EXISTS(SELECT 1 FROM public.mass_waitlist w WHERE w.source_workbook_id=v_workbook AND w.event_id=v_old.id)
  ) THEN RAISE EXCEPTION 'COMMUNITY_POLICY_LOCKED_AFTER_REGISTRATION'; END IF;
  IF p_payload ? 'legacyRow' AND jsonb_typeof(p_payload->'legacyRow')='object' THEN
    p_payload:=jsonb_set(p_payload,'{legacyRow}',(p_payload->'legacyRow')-'ccCommunityEvent');
  END IF;
  if nullif(trim(coalesce(p_event_id,'')),'') is null then
    if to_regprocedure('public.cc_mass_event_create_v0550b42(text,jsonb,text)') is null then raise exception 'MASS_CREATE_CORE_MISSING'; end if;
    v_result:=public.cc_mass_event_create_v0550b42(v_workbook,p_payload,v_actor);
  else
    if to_regprocedure('public.cc_mass_event_update_v0550b42(text,text,jsonb,text)') is null then raise exception 'MASS_UPDATE_CORE_MISSING'; end if;
    v_result:=public.cc_mass_event_update_v0550b42(v_workbook,trim(p_event_id),p_payload,v_actor);
  end if;
  v_saved_id:=coalesce(nullif(v_result->>'id',''),nullif(trim(p_event_id),''));
  IF v_community IS NOT NULL OR v_old_community IS NOT NULL THEN
    IF v_saved_id IS NULL THEN RAISE EXCEPTION 'COMMUNITY_EVENT_SAVE_FAILED'; END IF;
    UPDATE public.mass_events SET legacy_row=CASE WHEN v_community IS NULL THEN legacy_row-'ccCommunityEvent' ELSE jsonb_set(legacy_row,'{ccCommunityEvent}',v_community,true) END
    WHERE source_workbook_id=v_workbook AND id=v_saved_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'COMMUNITY_EVENT_SAVE_FAILED'; END IF;
  END IF;
  return coalesce(v_result,'{}'::jsonb)||jsonb_build_object('managerId',v_manager_id);
end $function$;

CREATE OR REPLACE FUNCTION public.cc_mass_pass_for_email_v0550b43b(p_workbook_id text, p_email text, p_event_id text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
WITH ev AS (
  SELECT to_char(event_date,'YYYY-MM') month_key, legacy_row->'ccCommunityEvent' AS community, ((event_date+start_time) AT TIME ZONE 'Europe/Budapest') AS starts_at
  FROM public.mass_events
  WHERE source_workbook_id=p_workbook_id AND id=trim(coalesce(p_event_id,''))
  LIMIT 1
), target AS (
  SELECT coalesce((SELECT month_key FROM ev),to_char(now() AT TIME ZONE 'Europe/Budapest','YYYY-MM')) month_key
), historical AS (
  SELECT p.*
  FROM public.mass_passes p CROSS JOIN ev
  WHERE ev.community->>'policy'='PASS_SINCE'
    AND p.source_workbook_id=p_workbook_id
    AND lower(trim(coalesce(p.email,'')))=lower(trim(coalesce(p_email,'')))
    AND private.cc_community_pass_since_v1(p_workbook_id,p_email,p.pass_number,(ev.community->>'since')::date,ev.starts_at)
  ORDER BY p.purchase_date DESC NULLS LAST,p.source_row DESC NULLS LAST
  LIMIT 1
), candidates AS (
  SELECT p.*,
    (p.valid_month=(SELECT month_key FROM target)) AS canonical_match,
    EXISTS(
      SELECT 1 FROM public.mass_pass_month_overrides_b43 o
      WHERE o.source_workbook_id=p.source_workbook_id
        AND o.pass_number=p.pass_number
        AND lower(o.email)=lower(trim(coalesce(p_email,'')))
        AND o.valid_month=(SELECT month_key FROM target)
        AND o.active=true
    ) AS override_match
  FROM public.mass_passes p
  WHERE p.source_workbook_id=p_workbook_id
    AND lower(coalesce(p.email,''))=lower(trim(coalesce(p_email,'')))
  ORDER BY
    ((p.valid_month=(SELECT month_key FROM target)) OR EXISTS(
      SELECT 1 FROM public.mass_pass_month_overrides_b43 o
      WHERE o.source_workbook_id=p.source_workbook_id AND o.pass_number=p.pass_number
        AND lower(o.email)=lower(trim(coalesce(p_email,'')))
        AND o.valid_month=(SELECT month_key FROM target) AND o.active=true
    )) DESC,
    p.purchase_date DESC NULLS LAST,p.source_row DESC NULLS LAST
  LIMIT 1
)
SELECT CASE
WHEN EXISTS(SELECT 1 FROM ev WHERE community->>'policy'='PASS_SINCE') THEN
  CASE WHEN EXISTS(SELECT 1 FROM historical) THEN jsonb_build_object(
    'found',true,'passNumber',(SELECT pass_number FROM historical),
    'product',coalesce((SELECT product FROM historical),''),
    'group',coalesce((SELECT pass_group FROM historical),''),
    'email',coalesce((SELECT email FROM historical),''),
    'validMonth',coalesce((SELECT valid_month FROM historical),''),
    'season',coalesce((SELECT season FROM historical),''),
    'validForTarget',true,'targetMonth',(SELECT month_key FROM target),
    'reason','COMMUNITY_PASS_SINCE'
  ) ELSE jsonb_build_object('found',false,'email',lower(trim(coalesce(p_email,''))),'validForTarget',false,'targetMonth',(SELECT month_key FROM target),'reason','COMMUNITY_PASS_REQUIRED') END
WHEN EXISTS(SELECT 1 FROM candidates) THEN jsonb_build_object(
  'found',true,'passNumber',(SELECT pass_number FROM candidates),
  'product',coalesce((SELECT product FROM candidates),''),
  'group',coalesce((SELECT pass_group FROM candidates),''),
  'email',coalesce((SELECT email FROM candidates),''),
  'validMonth',coalesce((SELECT valid_month FROM candidates),''),
  'season',coalesce((SELECT season FROM candidates),''),
  'validForTarget',coalesce((SELECT canonical_match OR override_match FROM candidates),false),
  'targetMonth',(SELECT month_key FROM target)
) ELSE jsonb_build_object('found',false,'email',lower(trim(coalesce(p_email,''))),'targetMonth',(SELECT month_key FROM target)) END;
$function$;

CREATE OR REPLACE FUNCTION public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id text, p_pass_number text, p_email text, p_event_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_pass text := public.cc_mass_b43b_norm_pass_v0550b43b(p_pass_number);
  v_email text := lower(trim(coalesce(p_email,'')));
  v_p public.mass_passes%rowtype;
  v_event public.mass_events%rowtype;
  v_month text := '';
  v_latest_import timestamptz;
  v_override public.mass_pass_month_overrides_b43%rowtype;
  v_half boolean := false;
BEGIN
  SELECT * INTO v_event FROM public.mass_events WHERE source_workbook_id=p_workbook_id AND id=trim(coalesce(p_event_id,'')) LIMIT 1;
  IF FOUND AND v_event.legacy_row ? 'ccCommunityEvent' THEN
    IF upper(coalesce(v_event.session_type,''))<>'TÖMEGSPORT' OR coalesce(v_event.legacy_row->'ccCommunityEvent'->>'policy','') NOT IN ('PASS_SINCE','CURRENT_MONTH','OPEN') OR v_email='' THEN
      RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',false,'emailMatch',false,'reason','COMMUNITY_POLICY_INVALID');
    END IF;
    IF v_event.legacy_row->'ccCommunityEvent'->>'policy'='OPEN' THEN
      IF v_pass='' THEN RETURN jsonb_build_object('status','KÖZÖSSÉGI ESEMÉNY','found',false,'emailMatch',true,'reason','COMMUNITY_OPEN'); END IF;
      RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',false,'emailMatch',false,'reason','COMMUNITY_OPEN_NO_PASS');
    ELSIF v_event.legacy_row->'ccCommunityEvent'->>'policy'='PASS_SINCE' THEN
      IF private.cc_community_pass_since_v1(p_workbook_id,v_email,p_pass_number,(v_event.legacy_row->'ccCommunityEvent'->>'since')::date,((v_event.event_date+v_event.start_time) AT TIME ZONE 'Europe/Budapest')) THEN
        SELECT * INTO v_p FROM public.mass_passes p WHERE p.source_workbook_id=p_workbook_id AND lower(btrim(coalesce(p.email,'')))=v_email AND '#'||ltrim(lower(btrim(p.pass_number)),'#')='#'||ltrim(lower(btrim(p_pass_number)),'#') AND p.purchase_date>=((v_event.legacy_row->'ccCommunityEvent'->>'since')::date::timestamp AT TIME ZONE 'Europe/Budapest') AND p.purchase_date<=least(now(),((v_event.event_date+v_event.start_time) AT TIME ZONE 'Europe/Budapest')) ORDER BY p.purchase_date DESC LIMIT 1;
        RETURN jsonb_build_object('status','ÉRVÉNYES','found',true,'emailMatch',true,'passNumber',v_pass,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),'canonicalMonth',coalesce(v_p.valid_month,''),'validUntil',to_char(v_event.event_date,'YYYY-MM'),'validityOverride',false,'reason','COMMUNITY_PASS_SINCE');
      END IF;
      RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',false,'emailMatch',false,'reason','COMMUNITY_PASS_REQUIRED');
    ELSIF v_pass IN ('','ELSŐ EDZÉS','VENDÉG','#sport7') THEN
      RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',false,'emailMatch',false,'reason','COMMUNITY_PASS_REQUIRED');
    END IF;
  END IF;
  IF v_pass='ELSŐ EDZÉS' THEN
    RETURN jsonb_build_object('status','ELSŐ EDZÉS','found',false,'emailMatch',false,'product','','group','','validUntil','');
  END IF;

  IF v_pass='VENDÉG' THEN
    RETURN jsonb_build_object('status','VENDÉG','found',false,'emailMatch',false,'product','','group','','validUntil','');
  END IF;

  IF v_pass='' OR v_email='' THEN
    RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',false,'emailMatch',false,'product','','group','','validUntil','','reason','INPUT_INVALID');
  END IF;

  SELECT max(imported_at) INTO v_latest_import
  FROM public.mass_passes
  WHERE source_workbook_id=p_workbook_id;

  SELECT * INTO v_p
  FROM public.mass_passes
  WHERE source_workbook_id=p_workbook_id AND pass_number=v_pass
  ORDER BY purchase_date DESC NULLS LAST,source_row DESC NULLS LAST
  LIMIT 1;

  IF NOT FOUND THEN
    IF v_latest_import IS NULL OR v_latest_import < now()-interval '24 hours' THEN
      RETURN jsonb_build_object('status','ELLENŐRZÉSRE VÁR','found',false,'emailMatch',false,'product','','group','','validUntil','','reason','IMPORT_STALE_OR_UNKNOWN');
    END IF;
    RETURN jsonb_build_object('status','ELLENŐRZÉSRE VÁR','found',false,'emailMatch',false,'product','','group','','validUntil','','reason','PASS_NOT_FOUND_PENDING_REVIEW');
  END IF;

  IF coalesce(trim(v_p.email),'')='' THEN
    RETURN jsonb_build_object('status','ELLENŐRZÉSRE VÁR','found',true,'emailMatch',false,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),'validUntil','','reason','PASS_EMAIL_MISSING');
  END IF;

  IF lower(v_p.email)<>v_email THEN
    RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',true,'emailMatch',false,'product','','group','','validUntil','','reason','EMAIL_MISMATCH');
  END IF;

  SELECT * INTO v_event
  FROM public.mass_events
  WHERE source_workbook_id=p_workbook_id AND id=trim(coalesce(p_event_id,''))
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('status','ELLENŐRZÉSRE VÁR','found',true,'emailMatch',true,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),'validUntil','','reason','EVENT_MISSING');
  END IF;

  v_month:=to_char(v_event.event_date,'YYYY-MM');
  v_half:=lower(coalesce(v_p.product,'')) LIKE '%félhavi%' OR lower(coalesce(v_p.product,'')) LIKE '%felhavi%';

  -- TEMPORARY 2026 OCTOBER PASS GRACE: Mon-Thu 2-5 Nov, excluding Sundays.
  IF v_p.valid_month='2026-10'
     AND v_event.event_date BETWEEN DATE '2026-11-02' AND DATE '2026-11-05'
     AND EXTRACT(ISODOW FROM v_event.event_date)<>7
     AND (now() AT TIME ZONE 'Europe/Budapest') < TIMESTAMP '2026-11-06 00:00:00' THEN
    RETURN jsonb_build_object(
      'status','ÉRVÉNYES','found',true,'emailMatch',true,
      'passNumber',v_pass,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),
      'validUntil','2026-11','canonicalMonth','2026-10',
      'validityOverride',true,'validityOverrideMonth','2026-11',
      'validityOverrideNote','2026-11-05 csütörtökig, vasárnapi edzés kivételével'
    );
  END IF;



  IF v_half THEN
    RETURN jsonb_build_object('status','ELLENŐRZÉSRE VÁR','found',true,'emailMatch',true,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),'validUntil','','canonicalMonth',coalesce(v_p.valid_month,''),'reason','HALF_MONTH_MANUAL_REVIEW');
  END IF;

  IF coalesce(trim(v_p.valid_month),'')='' OR v_p.valid_month !~ '^[0-9]{4}-(0[1-9]|1[0-2])$' THEN
    RETURN jsonb_build_object('status','ELLENŐRZÉSRE VÁR','found',true,'emailMatch',true,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),'validUntil','','canonicalMonth',coalesce(v_p.valid_month,''),'reason','PASS_MONTH_UNKNOWN');
  END IF;

  SELECT * INTO v_override
  FROM public.mass_pass_month_overrides_b43
  WHERE source_workbook_id=p_workbook_id
    AND pass_number=v_pass
    AND lower(email)=v_email
    AND valid_month=v_month
    AND active=true
  ORDER BY modified_at DESC NULLS LAST,source_row DESC NULLS LAST
  LIMIT 1;

  IF v_p.valid_month=v_month OR FOUND THEN
    RETURN jsonb_build_object(
      'status','ÉRVÉNYES','found',true,'emailMatch',true,
      'passNumber',v_pass,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),
      'validUntil',v_month,'canonicalMonth',coalesce(v_p.valid_month,''),
      'validityOverride',(v_p.valid_month<>v_month),
      'validityOverrideMonth',CASE WHEN v_p.valid_month<>v_month THEN v_month ELSE '' END,
      'validityOverrideNote',CASE WHEN v_p.valid_month<>v_month THEN coalesce(v_override.note,'') ELSE '' END
    );
  END IF;

  RETURN jsonb_build_object(
    'status','ÉRVÉNYTELEN','found',true,'emailMatch',true,
    'passNumber',v_pass,'product','','group','','validUntil','',
    'canonicalMonth',coalesce(v_p.valid_month,''),'reason','MONTH_MISMATCH'
  );
END
$function$;
