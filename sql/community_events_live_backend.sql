-- Community events: staged LIVE backend; community public registration remains closed.
CREATE FUNCTION private.cc_community_pass_since_v1(p_workbook_id text,p_email text,p_pass_number text,p_since date,p_event_start timestamptz)
RETURNS boolean LANGUAGE sql STABLE SET search_path TO '' AS $fn$
  SELECT coalesce(p_since <= (p_event_start AT TIME ZONE 'Europe/Budapest')::date AND EXISTS (
    SELECT 1 FROM public.mass_passes p
    WHERE p.source_workbook_id=p_workbook_id
      AND lower(btrim(coalesce(p.email,'')))=lower(btrim(coalesce(p_email,'')))
      AND btrim(coalesce(p_email,''))<>''
      AND btrim(coalesce(p_pass_number,''))<>''
      AND '#'||ltrim(lower(btrim(p.pass_number)),'#')='#'||ltrim(lower(btrim(p_pass_number)),'#')
      AND upper(ltrim(btrim(p_pass_number),'#')) NOT IN ('ELSŐ EDZÉS','VENDÉG','SPORT7')
      AND p.purchase_date >= (p_since::timestamp AT TIME ZONE 'Europe/Budapest')
      AND p.purchase_date <= least(now(),p_event_start)
  ),false)
$fn$;
REVOKE ALL ON FUNCTION private.cc_community_pass_since_v1(text,text,text,date,timestamptz) FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.cc_manager_mass_event_detail_v1(p_event_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'private', 'pg_temp'
AS $function$
declare
  v_manager_id uuid;
  v_event public.mass_events%rowtype;
  v_result jsonb;
begin
  v_manager_id:=private.cc_manager_require_any_v1('mass.trainings','view');

  select * into v_event from public.mass_events e
  where e.id=trim(coalesce(p_event_id,''))
    and upper(coalesce(e.session_type,''))<>'VERSENYSPORT'
  limit 1;
  if not found then raise exception 'MASS_EVENT_NOT_FOUND'; end if;

  select jsonb_build_object(
    'event',jsonb_build_object(
      'eventId',v_event.id,
      'eventDate',v_event.event_date,
      'startsAt',((v_event.event_date+v_event.start_time) at time zone 'Europe/Budapest'),
      'endsAt',case when v_event.end_time is null then null else ((v_event.event_date+v_event.end_time) at time zone 'Europe/Budapest') end,
      'level',coalesce(v_event.level,''),
      'communityEvent',v_event.legacy_row->'ccCommunityEvent',
      'court',coalesce(v_event.court,''),
      'capacity',coalesce(v_event.capacity,0),
      'newLimit',case when coalesce(v_event.new_limit,0)>0 then v_event.new_limit else coalesce(v_event.capacity,0) end,
      'cancellationHours',coalesce(v_event.cancellation_hours,0),
      'publicRegistrationActive',coalesce(v_event.public_registration_active,false),
      'registrationMode',case when lower(coalesce(v_event.legacy_row->>'managerWaitlistOnly','false')) in ('true','1','igen','yes') then 'WAITLIST_ONLY' else 'OPEN' end,
      'sessionType',coalesce(v_event.session_type,''),
      'color',coalesce(v_event.color,''),
      'active',v_event.active
    ),
    'bookings',coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',b.id,'submittedAt',b.submitted_at,'name',coalesce(b.name,''),'email',coalesce(b.email,''),
        'passNumber',coalesce(b.pass_number,''),'source',coalesce(b.source,''),'passStatus',coalesce(b.pass_status,''),
        'bookingStatus',coalesce(b.booking_status,''),'attendance',coalesce(b.attendance,''),
        'cancellationDeadline',b.cancellation_deadline,'note',coalesce(b.note,'')
      ) order by b.submitted_at,b.name)
      from public.mass_bookings b
      where b.source_workbook_id=v_event.source_workbook_id and b.event_id=v_event.id
        and coalesce(b.booking_status,'') not in ('LEMONDVA','KÉSŐN LEMONDVA')
    ),'[]'::jsonb),
    'waitlist',coalesce((
      select jsonb_agg(jsonb_build_object(
        'id',w.id,'submittedAt',w.submitted_at,'name',coalesce(w.name,''),'email',coalesce(w.email,''),
        'passNumber',coalesce(w.pass_number,''),'passStatus',coalesce(w.pass_status,''),
        'status',coalesce(w.waitlist_status,''),'offeredAt',w.offered_at,'expires',w.offer_expires_at,'note',coalesce(w.note,'')
      ) order by w.submitted_at,w.id)
      from public.mass_waitlist w
      where w.source_workbook_id=v_event.source_workbook_id and w.event_id=v_event.id
        and w.waitlist_status in ('VÁRAKOZIK','HELY FELAJÁNLVA')
    ),'[]'::jsonb)
  ) into v_result;

  return v_result;
end
$function$;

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
    -- Until actual public router is verified, create internal events only.
    p_payload:=p_payload||jsonb_build_object('publicRegistrationActive',false);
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

CREATE OR REPLACE FUNCTION public.cc_mass_booking_create_v0550b4(p_workbook_id text, p_payload jsonb, p_actor text DEFAULT 'public'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_id text := trim(coalesce(p_payload->>'id', ''));
  v_event_id text := trim(coalesce(p_payload->>'eventId', ''));
  v_email text := lower(trim(coalesce(p_payload->>'email', '')));
  v_pass text := trim(coalesce(p_payload->>'passNumber', ''));
  v_source text := trim(coalesce(p_payload->>'source', 'ÚJ WEB'));
  v_bucket text := upper(trim(coalesce(p_payload->>'capacityBucket', 'ÚJ')));
  v_event public.mass_events%rowtype;
  v_total_active integer := 0;
  v_new_active integer := 0;
  v_reserved integer := 0;
  v_total_limit integer := 0;
  v_new_limit integer := 0;
  v_total_free integer := 0;
  v_new_free integer := 0;
BEGIN
  IF v_id = '' OR v_event_id = '' OR v_email = '' THEN
    RAISE EXCEPTION 'BOOKING_REQUIRED_FIELDS_MISSING';
  END IF;

  -- Eventenként tranzakciós lock: két párhuzamos foglalás ne vihesse túl a limitet.
  PERFORM pg_advisory_xact_lock(hashtext(p_workbook_id || ':' || v_event_id));

  SELECT *
    INTO v_event
  FROM public.mass_events e
  WHERE e.source_workbook_id = p_workbook_id
    AND e.id = v_event_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'EVENT_NOT_FOUND';
  END IF;


  IF v_event.legacy_row ? 'ccCommunityEvent' THEN
    DECLARE
      v_checked jsonb:=public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(p_payload->>'passNumber',''),v_email,v_event_id);
      v_policy text:=v_event.legacy_row->'ccCommunityEvent'->>'policy';
    BEGIN
      IF v_event.public_registration_active IS NOT TRUE THEN RAISE EXCEPTION 'EVENT_INACTIVE'; END IF;
      IF NOT coalesce((v_policy='PASS_SINCE' AND v_checked->>'reason'='COMMUNITY_PASS_SINCE') OR (v_policy='CURRENT_MONTH' AND v_checked->>'status'='ÉRVÉNYES') OR (v_policy='OPEN' AND v_checked->>'reason'='COMMUNITY_OPEN'),false) THEN
        RAISE EXCEPTION 'COMMUNITY_REGISTRATION_NOT_ELIGIBLE';
      END IF;
      p_payload:=jsonb_set(coalesce(p_payload,'{}'::jsonb),'{passStatus}',to_jsonb(v_checked->>'status'),true);
    END;
  END IF;

  IF v_event.active IS NOT TRUE THEN
    RAISE EXCEPTION 'EVENT_INACTIVE';
  END IF;

  IF v_event.event_date IS NULL OR v_event.start_time IS NULL THEN
    RAISE EXCEPTION 'EVENT_DATETIME_INVALID';
  END IF;

  IF ((v_event.event_date + v_event.start_time) AT TIME ZONE 'Europe/Budapest') <= now() THEN
    RAISE EXCEPTION 'EVENT_ALREADY_STARTED';
  END IF;
  IF v_event.event_date IS NULL OR v_event.start_time IS NULL THEN RAISE EXCEPTION 'EVENT_DATETIME_INVALID'; END IF;
  IF NOT (v_event.id = '20261102-HA-01' AND v_event.event_date = DATE '2026-11-02' AND v_event.start_time = TIME '20:00:00') AND ((v_event.event_date + v_event.start_time) AT TIME ZONE 'Europe/Budapest') <= now() + interval '2 hours' THEN
    RAISE EXCEPTION 'BOOKING_CLOSED_2H';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.mass_bookings b
    WHERE b.source_workbook_id = p_workbook_id
      AND b.event_id = v_event_id
      AND lower(coalesce(b.email,'')) = v_email
      AND b.booking_status = 'AKTÍV'
  ) THEN
    RAISE EXCEPTION 'DUPLICATE_EMAIL_BOOKING';
  END IF;

  IF upper(v_pass) <> 'ELSŐ EDZÉS'
     AND v_pass <> ''
     AND EXISTS (
       SELECT 1
       FROM public.mass_bookings b
       WHERE b.source_workbook_id = p_workbook_id
         AND b.event_id = v_event_id
         AND lower(coalesce(b.pass_number,'')) = lower(v_pass)
         AND b.booking_status = 'AKTÍV'
     ) THEN
    RAISE EXCEPTION 'DUPLICATE_PASS_BOOKING';
  END IF;

  SELECT count(*)
    INTO v_total_active
  FROM public.mass_bookings b
  WHERE b.source_workbook_id = p_workbook_id
    AND b.event_id = v_event_id
    AND b.booking_status = 'AKTÍV';

  SELECT count(*)
    INTO v_new_active
  FROM public.mass_bookings b
  WHERE b.source_workbook_id = p_workbook_id
    AND b.event_id = v_event_id
    AND b.booking_status = 'AKTÍV'
    AND (
      upper(coalesce(b.capacity_bucket,'')) IN ('ÚJ','UJ')
      OR (
        coalesce(b.capacity_bucket,'') = ''
        AND upper(coalesce(b.source,'')) IN ('ÚJ WEB','VÁRÓLISTA')
      )
    );

  SELECT count(*)
    INTO v_reserved
  FROM public.mass_waitlist w
  WHERE w.source_workbook_id = p_workbook_id
    AND w.event_id = v_event_id
    AND w.waitlist_status = 'HELY FELAJÁNLVA'
    AND w.offer_expires_at IS NOT NULL
    AND w.offer_expires_at > now();

  v_total_limit := GREATEST(COALESCE(v_event.capacity, 0), 0);
  v_new_limit := GREATEST(
    COALESCE(NULLIF(v_event.new_limit, 0), v_total_limit),
    0
  );

  IF v_total_active + v_reserved >= v_total_limit
     OR v_new_active + v_reserved >= v_new_limit THEN
    RAISE EXCEPTION 'CAPACITY_FULL';
  END IF;

  INSERT INTO public.mass_bookings (
    id,
    source_workbook_id,
    source_row,
    submitted_at,
    event_id,
    name,
    email,
    pass_number,
    source,
    pass_status,
    booking_status,
    attendance,
    cancellation_deadline,
    cancelled_at,
    cancellation_type,
    note,
    cancellation_token,
    capacity_bucket,
    athlete_id,
    legacy_row,
    migration_run_id,
    updated_at
  )
  VALUES (
    v_id,
    p_workbook_id,
    NULL,
    COALESCE(NULLIF(p_payload->>'submittedAt','')::timestamptz, now()),
    v_event_id,
    NULLIF(trim(coalesce(p_payload->>'name','')), ''),
    v_email,
    NULLIF(v_pass, ''),
    NULLIF(v_source, ''),
    NULLIF(trim(coalesce(p_payload->>'passStatus','')), ''),
    COALESCE(NULLIF(trim(coalesce(p_payload->>'bookingStatus','')), ''), 'AKTÍV'),
    COALESCE(NULLIF(trim(coalesce(p_payload->>'attendance','')), ''), 'NINCS RÖGZÍTVE'),
    NULLIF(p_payload->>'cancellationDeadline','')::timestamptz,
    NULLIF(p_payload->>'cancelledAt','')::timestamptz,
    NULLIF(trim(coalesce(p_payload->>'cancellationType','')), ''),
    NULLIF(coalesce(p_payload->>'note',''), ''),
    NULLIF(trim(coalesce(p_payload->>'cancellationToken','')), ''),
    COALESCE(NULLIF(trim(coalesce(p_payload->>'capacityBucket','')), ''), 'ÚJ'),
    NULLIF(trim(coalesce(p_payload->>'athleteId','')), ''),
    COALESCE(p_payload->'legacyRow', '{}'::jsonb),
    'LIVE-B4',
    now()
  );

  v_total_free := GREATEST(v_total_limit - v_total_active - v_reserved - 1, 0);
  v_new_free := GREATEST(v_new_limit - v_new_active - v_reserved - 1, 0);

  INSERT INTO public.mass_live_write_audit(
    source_workbook_id, operation, entity_type, entity_id, actor, payload
  )
  VALUES (
    p_workbook_id, 'create', 'mass_booking', v_id, nullif(trim(p_actor), ''), p_payload
  );

  RETURN jsonb_build_object(
    'ok', true,
    'bookingId', v_id,
    'remaining', LEAST(v_total_free, v_new_free)
  );
END
$function$;

CREATE OR REPLACE FUNCTION public.cc_mass_booking_create_v0550b41(p_workbook_id text, p_payload jsonb, p_actor text DEFAULT 'public'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_id text:=trim(coalesce(p_payload->>'id',''));
  v_event_id text:=trim(coalesce(p_payload->>'eventId',''));
  v_email text:=lower(trim(coalesce(p_payload->>'email','')));
  v_pass text:=trim(coalesce(p_payload->>'passNumber',''));
  v_source text:=trim(coalesce(p_payload->>'source','ÚJ WEB'));
  v_event public.mass_events%rowtype;
  v_total integer:=0;
  v_new integer:=0;
  v_reserved integer:=0;
  v_total_limit integer:=0;
  v_new_limit integer:=0;
begin
  if v_id='' or v_event_id='' or v_email='' then raise exception 'BOOKING_REQUIRED_FIELDS_MISSING'; end if;

  perform pg_advisory_xact_lock(hashtext(p_workbook_id || ':event:' || v_event_id));

  select * into v_event from public.mass_events e
  where e.source_workbook_id=p_workbook_id and e.id=v_event_id
  for update;

  if not found then raise exception 'EVENT_NOT_FOUND'; end if;

  IF v_event.legacy_row ? 'ccCommunityEvent' THEN
    DECLARE
      v_checked jsonb:=public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(p_payload->>'passNumber',''),v_email,v_event_id);
      v_policy text:=v_event.legacy_row->'ccCommunityEvent'->>'policy';
    BEGIN
      IF v_event.public_registration_active IS NOT TRUE THEN RAISE EXCEPTION 'EVENT_INACTIVE'; END IF;
      IF NOT coalesce((v_policy='PASS_SINCE' AND v_checked->>'reason'='COMMUNITY_PASS_SINCE') OR (v_policy='CURRENT_MONTH' AND v_checked->>'status'='ÉRVÉNYES') OR (v_policy='OPEN' AND v_checked->>'reason'='COMMUNITY_OPEN'),false) THEN
        RAISE EXCEPTION 'COMMUNITY_REGISTRATION_NOT_ELIGIBLE';
      END IF;
      p_payload:=jsonb_set(coalesce(p_payload,'{}'::jsonb),'{passStatus}',to_jsonb(v_checked->>'status'),true);
    END;
  END IF;

  if v_event.active is not true or v_event.public_registration_active is not true then raise exception 'EVENT_INACTIVE'; end if;
  if ((v_event.event_date+v_event.start_time) at time zone 'Europe/Budapest')<=now() then raise exception 'EVENT_ALREADY_STARTED'; end if;
  IF v_event.event_date IS NULL OR v_event.start_time IS NULL THEN RAISE EXCEPTION 'EVENT_DATETIME_INVALID'; END IF;
  IF NOT (v_event.id = '20261102-HA-01' AND v_event.event_date = DATE '2026-11-02' AND v_event.start_time = TIME '20:00:00') AND ((v_event.event_date + v_event.start_time) AT TIME ZONE 'Europe/Budapest') <= now() + interval '2 hours' THEN
    RAISE EXCEPTION 'BOOKING_CLOSED_2H';
  END IF;

  if upper(v_source)='SPORT7' and upper(coalesce(v_event.session_type,''))<>'SPORT7' then raise exception 'REGISTRATION_MODE_MISMATCH'; end if;
  if upper(v_source)<>'SPORT7' and upper(coalesce(v_event.session_type,''))='SPORT7' then raise exception 'REGISTRATION_MODE_MISMATCH'; end if;

  if lower(coalesce(v_event.legacy_row->>'managerWaitlistOnly','false')) in ('true','1','igen','yes') then
    raise exception 'CAPACITY_FULL';
  end if;

  if exists(select 1 from public.mass_bookings b where b.source_workbook_id=p_workbook_id and b.event_id=v_event_id and lower(coalesce(b.email,''))=v_email and b.booking_status='AKTÍV') then raise exception 'DUPLICATE_EMAIL_BOOKING'; end if;

  if upper(v_pass)<>'ELSŐ EDZÉS' and v_pass<>'' and exists(select 1 from public.mass_bookings b where b.source_workbook_id=p_workbook_id and b.event_id=v_event_id and lower(coalesce(b.pass_number,''))=lower(v_pass) and b.booking_status='AKTÍV') then raise exception 'DUPLICATE_PASS_BOOKING'; end if;

  if exists(
    select 1 from public.mass_bookings b join public.mass_events e on e.source_workbook_id=b.source_workbook_id and e.id=b.event_id
    where b.source_workbook_id=p_workbook_id and lower(coalesce(b.email,''))=v_email and b.booking_status='AKTÍV' and b.event_id<>v_event_id and e.event_date=v_event.event_date and e.start_time=v_event.start_time
  ) or exists(
    select 1 from public.mass_waitlist w join public.mass_events e on e.source_workbook_id=w.source_workbook_id and e.id=w.event_id
    where w.source_workbook_id=p_workbook_id and lower(coalesce(w.email,''))=v_email and w.event_id<>v_event_id and w.waitlist_status in ('VÁRAKOZIK','HELY FELAJÁNLVA') and (w.waitlist_status<>'HELY FELAJÁNLVA' or w.offer_expires_at is null or w.offer_expires_at>now()) and e.event_date=v_event.event_date and e.start_time=v_event.start_time
  ) then raise exception 'SAME_SLOT_CONFLICT'; end if;

  select count(*)::integer into v_total from public.mass_bookings b where b.source_workbook_id=p_workbook_id and b.event_id=v_event_id and b.booking_status='AKTÍV';
  select count(*)::integer into v_new from public.mass_bookings b where b.source_workbook_id=p_workbook_id and b.event_id=v_event_id and b.booking_status='AKTÍV' and (upper(coalesce(b.capacity_bucket,'')) in ('ÚJ','UJ') or (coalesce(b.capacity_bucket,'')='' and upper(coalesce(b.source,'')) in ('ÚJ WEB','VÁRÓLISTA')));
  select count(*)::integer into v_reserved from public.mass_waitlist w where w.source_workbook_id=p_workbook_id and w.event_id=v_event_id and w.waitlist_status='HELY FELAJÁNLVA' and w.offer_expires_at is not null and w.offer_expires_at>now();

  v_total_limit:=greatest(coalesce(v_event.capacity,0),0);
  v_new_limit:=greatest(case when coalesce(v_event.new_limit,0)>0 then v_event.new_limit else v_total_limit end,0);
  if v_total+v_reserved>=v_total_limit or v_new+v_reserved>=v_new_limit then raise exception 'CAPACITY_FULL'; end if;

  insert into public.mass_bookings(
    id,source_workbook_id,source_row,submitted_at,event_id,name,email,pass_number,source,pass_status,booking_status,attendance,cancellation_deadline,cancelled_at,cancellation_type,note,cancellation_token,capacity_bucket,athlete_id,legacy_row,migration_run_id,updated_at
  ) values(
    v_id,p_workbook_id,null,coalesce(nullif(p_payload->>'submittedAt','')::timestamptz,now()),v_event_id,nullif(trim(coalesce(p_payload->>'name','')),''),v_email,nullif(v_pass,''),nullif(v_source,''),nullif(trim(coalesce(p_payload->>'passStatus','')),''),coalesce(nullif(trim(coalesce(p_payload->>'bookingStatus','')),''),'AKTÍV'),coalesce(nullif(trim(coalesce(p_payload->>'attendance','')),''),'NINCS RÖGZÍTVE'),nullif(p_payload->>'cancellationDeadline','')::timestamptz,null,null,nullif(coalesce(p_payload->>'note',''),''),nullif(trim(coalesce(p_payload->>'cancellationToken','')),''),coalesce(nullif(trim(coalesce(p_payload->>'capacityBucket','')),''),'ÚJ'),nullif(trim(coalesce(p_payload->>'athleteId','')),''),coalesce(p_payload->'legacyRow','{}'::jsonb),'LIVE-B4.1',now()
  );

  insert into public.mass_live_write_audit(source_workbook_id,operation,entity_type,entity_id,actor,payload)
  values(p_workbook_id,'create','mass_booking',v_id,nullif(trim(p_actor),''),p_payload);

  return jsonb_build_object('ok',true,'bookingId',v_id,'remaining',greatest(least(v_total_limit-v_total-v_reserved-1,v_new_limit-v_new-v_reserved-1),0));
end
$function$;

CREATE OR REPLACE FUNCTION public.cc_mass_event_get_v0550b41(p_workbook_id text, p_event_id text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
SELECT coalesce(
  (
    SELECT jsonb_build_object(
      'id', e.id,
      'eventDate', e.event_date,
      'start', to_char(e.start_time,'HH24:MI'),
      'end', to_char(e.end_time,'HH24:MI'),
      'level', coalesce(e.level,''),
      'communityEvent',e.legacy_row->'ccCommunityEvent',
      'court', coalesce(e.court,''),
      'capacity', coalesce(e.capacity,0),
      'newLimit', CASE WHEN coalesce(e.new_limit,0) > 0 THEN e.new_limit ELSE coalesce(e.capacity,0) END,
      'cancellationHours', coalesce(e.cancellation_hours,0),
      'active', e.active,
      'publicRegistrationActive', e.public_registration_active,
      'sessionType', coalesce(e.session_type,''),
      'visibility', coalesce(e.visibility,''),
      'eventType', coalesce(e.event_type,'EDZÉS'),
      'color', coalesce(e.color,''),
      'startsAt', ((e.event_date + e.start_time) AT TIME ZONE 'Europe/Budapest')
    )
    FROM public.mass_events e
    WHERE e.source_workbook_id = p_workbook_id
      AND e.id = p_event_id
    LIMIT 1
  ),
  'null'::jsonb
);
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
        RETURN jsonb_build_object('status','ÉRVÉNYES','found',true,'emailMatch',true,'passNumber',v_pass,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),'canonicalMonth',coalesce(v_p.valid_month,''),'reason','COMMUNITY_PASS_SINCE');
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

CREATE OR REPLACE FUNCTION public.cc_mass_public_catalog_v1(p_mode text DEFAULT 'NORMAL'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_mode text := upper(trim(coalesce(p_mode, 'NORMAL')));
  v_scope_count integer;
  v_workbook text;
  v_catalog jsonb;
  v_trainings jsonb;
begin
  if v_mode not in ('NORMAL', 'SPORT7') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_MODE');
  end if;

  select count(distinct e.source_workbook_id), min(e.source_workbook_id)
    into v_scope_count, v_workbook
  from public.mass_events e;

  if v_scope_count <> 1 or v_workbook is null then
    return jsonb_build_object('ok', false, 'error', 'WORKBOOK_SCOPE_UNAVAILABLE');
  end if;

  select public.cc_mass_public_trainings_v0550b41(v_workbook, v_mode)
    into v_catalog;

  with counts as (
    select w.event_id, count(*)::integer as waiting
    from public.mass_waitlist w
    where w.source_workbook_id = v_workbook
      and (
        w.waitlist_status = 'VÁRAKOZIK'
        or (
          w.waitlist_status = 'HELY FELAJÁNLVA'
          and w.offer_expires_at > now()
        )
      )
    group by w.event_id
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', item.value->>'id',
    'date', item.value->>'date',
    'start', item.value->>'start',
    'end', item.value->>'end',
    'level', item.value->>'level',
    'communityEvent', item.value->'communityEvent',
    'court', item.value->>'court',
    'free', (item.value->>'free')::integer,
    'status', item.value->>'status',
    'category', item.value->>'category',
    'registrationMode', item.value->>'registrationMode',
    'waitlistCount', coalesce(c.waiting, 0)
  ) order by item.ordinality), '[]'::jsonb)
    into v_trainings
  from jsonb_array_elements(coalesce(v_catalog, '[]'::jsonb))
    with ordinality as item(value, ordinality)
  left join counts c on c.event_id = item.value->>'id';

  return jsonb_build_object(
    'ok', true,
    'source', 'supabase',
    'trainings', coalesce(v_trainings, '[]'::jsonb)
  );
end;
$function$;

CREATE OR REPLACE FUNCTION public.cc_mass_public_trainings_v0550b41(p_workbook_id text, p_mode text DEFAULT 'NORMAL'::text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
with booking_counts as (
  select
    b.event_id,
    count(*) filter (where b.booking_status='AKTÍV')::integer as total_active,
    count(*) filter (
      where b.booking_status='AKTÍV'
        and (
          upper(coalesce(b.capacity_bucket,'')) in ('ÚJ','UJ')
          or (coalesce(b.capacity_bucket,'')='' and upper(coalesce(b.source,'')) in ('ÚJ WEB','VÁRÓLISTA'))
        )
    )::integer as new_active
  from public.mass_bookings b
  where b.source_workbook_id=p_workbook_id
  group by b.event_id
),
wait_counts as (
  select
    w.event_id,
    count(*)::integer as reserved
  from public.mass_waitlist w
  where w.source_workbook_id=p_workbook_id
    and w.waitlist_status='HELY FELAJÁNLVA'
    and w.offer_expires_at is not null
    and w.offer_expires_at>now()
  group by w.event_id
),
rows as (
  select
    e.*,
    coalesce(b.total_active,0) as total_active,
    coalesce(b.new_active,0) as new_active,
    coalesce(w.reserved,0) as reserved,
    greatest(coalesce(e.capacity,0),0) as total_limit,
    greatest(case when coalesce(e.new_limit,0)>0 then e.new_limit else coalesce(e.capacity,0) end,0) as new_limit_effective,
    lower(coalesce(e.legacy_row->>'managerWaitlistOnly','false')) in ('true','1','igen','yes') as manager_waitlist_only
  from public.mass_events e
  left join booking_counts b on b.event_id=e.id
  left join wait_counts w on w.event_id=e.id
  where e.source_workbook_id=p_workbook_id
    and e.active is true
    and e.public_registration_active is true
    and e.event_date >= (now() at time zone 'Europe/Budapest')::date
    and (
      case when upper(trim(coalesce(p_mode,'NORMAL')))='SPORT7'
        then upper(trim(coalesce(e.session_type,'')))='SPORT7'
        else upper(trim(coalesce(e.session_type,'')))<>'SPORT7'
      end
    )
)
select coalesce(
  jsonb_agg(
    jsonb_build_object(
      'id',id,
      'date',to_char(event_date,'YYYY.MM.DD.'),
      'start',to_char(start_time,'HH24:MI'),
      'end',to_char(end_time,'HH24:MI'),
      'level',coalesce(level,''),
      'communityEvent',legacy_row->'ccCommunityEvent',
      'court',coalesce(court,''),
      'category',upper(coalesce(session_type,'')),
      'limit',new_limit_effective,
      'totalLimit',total_limit,
      'newSystemLimit',new_limit_effective,
      'registered',new_active,
      'totalRegistered',total_active,
      'reserved',reserved,
      'registrationMode',case when manager_waitlist_only then 'WAITLIST_ONLY' else 'OPEN' end,
      'free',case when manager_waitlist_only then 0 else greatest(
        least(total_limit-total_active-reserved,new_limit_effective-new_active-reserved),0
      ) end,
      'status',case
        when manager_waitlist_only then 'BETELT'
        when least(total_limit-total_active-reserved,new_limit_effective-new_active-reserved)<=0 then 'BETELT'
        else ''
      end
    ) order by event_date,start_time,id
  ),'[]'::jsonb
)
from rows;
$function$;

CREATE OR REPLACE FUNCTION public.cc_mass_waitlist_decide_v0550b41(p_workbook_id text, p_token_hash text, p_action text, p_booking_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_w public.mass_waitlist%rowtype;
  v_event public.mass_events%rowtype;
  v_action text := lower(trim(coalesce(p_action,'')));
  v_used boolean := false;
  v_booking_id text;
  v_cancel_hash text;
  v_note text;
  v_total integer := 0;
  v_new integer := 0;
  v_total_limit integer := 0;
  v_new_limit integer := 0;
  v_deadline timestamptz;
BEGIN
  IF v_action NOT IN ('accept','decline') THEN RAISE EXCEPTION 'WAITLIST_ACTION_INVALID'; END IF;

  SELECT * INTO v_w
  FROM public.mass_waitlist w
  WHERE w.source_workbook_id=p_workbook_id
    AND (w.token_hash=p_token_hash OR w.token_hash='USED:'||p_token_hash)
  LIMIT 1 FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'WAITLIST_TOKEN_INVALID'; END IF;
  v_used := left(coalesce(v_w.token_hash,''),5)='USED:';

  IF v_used THEN
    RETURN jsonb_build_object('ok',v_w.waitlist_status IN ('ELFOGADVA','ELUTASÍTVA'),'already',true,'status',v_w.waitlist_status,'trainingId',v_w.event_id);
  END IF;

  IF v_w.waitlist_status<>'HELY FELAJÁNLVA' THEN RAISE EXCEPTION 'WAITLIST_OFFER_INACTIVE'; END IF;
  IF v_w.offer_expires_at IS NULL OR v_w.offer_expires_at<=now() THEN
    UPDATE public.mass_waitlist SET waitlist_status='LEJÁRT',token_hash='USED:'||p_token_hash,migration_run_id='LIVE-B4.1',updated_at=now() WHERE id=v_w.id;
    RETURN jsonb_build_object('ok',false,'expired',true,'status','LEJÁRT','trainingId',v_w.event_id);
  END IF;

  IF v_action='decline' THEN
    UPDATE public.mass_waitlist SET waitlist_status='ELUTASÍTVA',token_hash='USED:'||p_token_hash,migration_run_id='LIVE-B4.1',updated_at=now() WHERE id=v_w.id;
    RETURN jsonb_build_object('ok',true,'declined',true,'status','ELUTASÍTVA','trainingId',v_w.event_id);
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext(p_workbook_id || ':event:' || v_w.event_id));
  SELECT * INTO v_event FROM public.mass_events e
  WHERE e.source_workbook_id=p_workbook_id AND e.id=v_w.event_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'EVENT_NOT_FOUND'; END IF;

  IF v_event.legacy_row ? 'ccCommunityEvent' THEN
    DECLARE
      v_checked jsonb:=public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(v_w.pass_number,''),v_w.email,v_w.event_id);
      v_policy text:=v_event.legacy_row->'ccCommunityEvent'->>'policy';
    BEGIN
      IF v_event.public_registration_active IS NOT TRUE THEN RAISE EXCEPTION 'EVENT_INACTIVE'; END IF;
      IF NOT coalesce((v_policy='PASS_SINCE' AND v_checked->>'reason'='COMMUNITY_PASS_SINCE') OR (v_policy='CURRENT_MONTH' AND v_checked->>'status'='ÉRVÉNYES') OR (v_policy='OPEN' AND v_checked->>'reason'='COMMUNITY_OPEN'),false) THEN
        RAISE EXCEPTION 'COMMUNITY_REGISTRATION_NOT_ELIGIBLE';
      END IF;
      p_booking_payload:=jsonb_set(coalesce(p_booking_payload,'{}'::jsonb),'{passStatus}',to_jsonb(v_checked->>'status'),true);
    END;
  END IF;

  IF v_event.active IS NOT TRUE OR v_event.public_registration_active IS NOT TRUE THEN RAISE EXCEPTION 'EVENT_INACTIVE'; END IF;
  IF ((v_event.event_date+v_event.start_time) AT TIME ZONE 'Europe/Budapest')<=now() THEN RAISE EXCEPTION 'EVENT_ALREADY_STARTED'; END IF;
  IF v_event.event_date IS NULL OR v_event.start_time IS NULL THEN RAISE EXCEPTION 'EVENT_DATETIME_INVALID'; END IF;
  IF ((v_event.event_date + v_event.start_time) AT TIME ZONE 'Europe/Budapest') <= now() + interval '2 hours' THEN
    RAISE EXCEPTION 'BOOKING_CLOSED_2H';
  END IF;

  IF EXISTS(SELECT 1 FROM public.mass_bookings b WHERE b.source_workbook_id=p_workbook_id AND b.event_id=v_w.event_id AND lower(coalesce(b.email,''))=lower(coalesce(v_w.email,'')) AND b.booking_status='AKTÍV') THEN
    UPDATE public.mass_waitlist SET waitlist_status='ELFOGADVA',token_hash='USED:'||p_token_hash,migration_run_id='LIVE-B4.1',updated_at=now() WHERE id=v_w.id;
    RETURN jsonb_build_object('ok',true,'alreadyBooked',true,'status','ELFOGADVA','trainingId',v_w.event_id);
  END IF;

  SELECT count(*)::integer INTO v_total FROM public.mass_bookings b
  WHERE b.source_workbook_id=p_workbook_id AND b.event_id=v_w.event_id AND b.booking_status='AKTÍV';
  SELECT count(*)::integer INTO v_new FROM public.mass_bookings b
  WHERE b.source_workbook_id=p_workbook_id AND b.event_id=v_w.event_id AND b.booking_status='AKTÍV'
    AND (upper(coalesce(b.capacity_bucket,'')) IN ('ÚJ','UJ') OR (coalesce(b.capacity_bucket,'')='' AND upper(coalesce(b.source,'')) IN ('ÚJ WEB','VÁRÓLISTA')));

  v_total_limit:=greatest(coalesce(v_event.capacity,0),0);
  v_new_limit:=greatest(CASE WHEN coalesce(v_event.new_limit,0)>0 THEN v_event.new_limit ELSE v_total_limit END,0);
  IF v_total>=v_total_limit OR v_new>=v_new_limit THEN RAISE EXCEPTION 'CAPACITY_FULL'; END IF;

  v_booking_id:=trim(coalesce(p_booking_payload->>'id',''));
  v_cancel_hash:=trim(coalesce(p_booking_payload->>'cancellationToken',''));
  v_note:=coalesce(p_booking_payload->>'note','');
  IF v_booking_id='' OR v_cancel_hash='' THEN RAISE EXCEPTION 'BOOKING_REQUIRED_FIELDS_MISSING'; END IF;

  v_deadline:=((v_event.event_date+v_event.start_time) AT TIME ZONE 'Europe/Budapest') - (coalesce(v_event.cancellation_hours,0)::double precision * interval '1 hour');

  INSERT INTO public.mass_bookings(
    id,source_workbook_id,submitted_at,event_id,name,email,pass_number,source,pass_status,booking_status,
    attendance,cancellation_deadline,note,cancellation_token,capacity_bucket,legacy_row,migration_run_id,updated_at
  ) VALUES (
    v_booking_id,p_workbook_id,now(),v_w.event_id,v_w.name,lower(v_w.email),v_w.pass_number,'VÁRÓLISTA',
    coalesce(NULLIF(p_booking_payload->>'passStatus',''),v_w.pass_status),'AKTÍV','NINCS RÖGZÍTVE',v_deadline,
    nullif(v_note,''),v_cancel_hash,'ÚJ','{}'::jsonb,'LIVE-B4.1',now()
  );

  UPDATE public.mass_waitlist
  SET pass_status=coalesce(NULLIF(p_booking_payload->>'passStatus',''),pass_status),waitlist_status='ELFOGADVA',
      token_hash='USED:'||p_token_hash,migration_run_id='LIVE-B4.1',updated_at=now()
  WHERE id=v_w.id;

  RETURN jsonb_build_object(
    'ok',true,'accepted',true,'status','ELFOGADVA','trainingId',v_w.event_id,'bookingId',v_booking_id,
    'cancellationDeadline',v_deadline
  );
END
$function$;

CREATE OR REPLACE FUNCTION public.cc_mass_waitlist_join_v0550b4(p_workbook_id text, p_payload jsonb, p_actor text DEFAULT 'public'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE
  v_id text := trim(coalesce(p_payload->>'id', ''));
  v_event_id text := trim(coalesce(p_payload->>'eventId', ''));
  v_email text := lower(trim(coalesce(p_payload->>'email', '')));
  v_event public.mass_events%rowtype;
BEGIN
  IF v_id = '' OR v_event_id = '' OR v_email = '' THEN
    RAISE EXCEPTION 'WAITLIST_REQUIRED_FIELDS_MISSING';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext(p_workbook_id || ':wait:' || v_event_id));

  SELECT *
    INTO v_event
  FROM public.mass_events e
  WHERE e.source_workbook_id = p_workbook_id
    AND e.id = v_event_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'EVENT_NOT_FOUND';
  END IF;


  IF v_event.legacy_row ? 'ccCommunityEvent' THEN
    DECLARE
      v_checked jsonb:=public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(p_payload->>'passNumber',''),v_email,v_event_id);
      v_policy text:=v_event.legacy_row->'ccCommunityEvent'->>'policy';
    BEGIN
      IF v_event.public_registration_active IS NOT TRUE THEN RAISE EXCEPTION 'EVENT_INACTIVE'; END IF;
      IF NOT coalesce((v_policy='PASS_SINCE' AND v_checked->>'reason'='COMMUNITY_PASS_SINCE') OR (v_policy='CURRENT_MONTH' AND v_checked->>'status'='ÉRVÉNYES') OR (v_policy='OPEN' AND v_checked->>'reason'='COMMUNITY_OPEN'),false) THEN
        RAISE EXCEPTION 'COMMUNITY_REGISTRATION_NOT_ELIGIBLE';
      END IF;
      p_payload:=jsonb_set(coalesce(p_payload,'{}'::jsonb),'{passStatus}',to_jsonb(v_checked->>'status'),true);
    END;
  END IF;

  IF v_event.active IS NOT TRUE THEN
    RAISE EXCEPTION 'EVENT_INACTIVE';
  END IF;
  IF v_event.event_date IS NULL OR v_event.start_time IS NULL THEN RAISE EXCEPTION 'EVENT_DATETIME_INVALID'; END IF;
  IF ((v_event.event_date + v_event.start_time) AT TIME ZONE 'Europe/Budapest') <= now() + interval '2 hours' THEN
    RAISE EXCEPTION 'BOOKING_CLOSED_2H';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.mass_waitlist w
    WHERE w.source_workbook_id = p_workbook_id
      AND w.event_id = v_event_id
      AND lower(coalesce(w.email,'')) = v_email
      AND w.waitlist_status IN ('VÁRAKOZIK','HELY FELAJÁNLVA')
  ) THEN
    RAISE EXCEPTION 'WAITLIST_DUPLICATE_EMAIL';
  END IF;

  INSERT INTO public.mass_waitlist (
    id,
    source_workbook_id,
    source_row,
    submitted_at,
    event_id,
    name,
    email,
    pass_number,
    pass_status,
    waitlist_status,
    offered_at,
    offer_expires_at,
    token_hash,
    note,
    legacy_row,
    migration_run_id,
    updated_at
  )
  VALUES (
    v_id,
    p_workbook_id,
    NULL,
    COALESCE(NULLIF(p_payload->>'submittedAt','')::timestamptz, now()),
    v_event_id,
    NULLIF(trim(coalesce(p_payload->>'name','')), ''),
    v_email,
    NULLIF(trim(coalesce(p_payload->>'passNumber','')), ''),
    NULLIF(trim(coalesce(p_payload->>'passStatus','')), ''),
    COALESCE(NULLIF(trim(coalesce(p_payload->>'waitlistStatus','')), ''), 'VÁRAKOZIK'),
    NULLIF(p_payload->>'offeredAt','')::timestamptz,
    NULLIF(p_payload->>'offerExpiresAt','')::timestamptz,
    NULLIF(trim(coalesce(p_payload->>'tokenHash','')), ''),
    NULLIF(coalesce(p_payload->>'note',''), ''),
    COALESCE(p_payload->'legacyRow', '{}'::jsonb),
    'LIVE-B4',
    now()
  );

  INSERT INTO public.mass_live_write_audit(
    source_workbook_id, operation, entity_type, entity_id, actor, payload
  )
  VALUES (
    p_workbook_id, 'create', 'mass_waitlist', v_id, nullif(trim(p_actor), ''), p_payload
  );

  RETURN jsonb_build_object('ok', true, 'waitlistId', v_id);
END
$function$;

CREATE OR REPLACE FUNCTION public.cc_mass_waitlist_join_v0550b41(p_workbook_id text, p_payload jsonb, p_actor text DEFAULT 'public'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_id text:=trim(coalesce(p_payload->>'id',''));
  v_event_id text:=trim(coalesce(p_payload->>'eventId',''));
  v_email text:=lower(trim(coalesce(p_payload->>'email','')));
  v_event public.mass_events%rowtype;
  v_total integer:=0;
  v_new integer:=0;
  v_reserved integer:=0;
  v_wait_count integer:=0;
  v_total_limit integer:=0;
  v_new_limit integer:=0;
  v_position integer:=0;
  v_waitlist_only boolean:=false;
begin
  if v_id='' or v_event_id='' or v_email='' then raise exception 'WAITLIST_REQUIRED_FIELDS_MISSING'; end if;

  perform pg_advisory_xact_lock(hashtext(p_workbook_id || ':event:' || v_event_id));

  select * into v_event from public.mass_events e where e.source_workbook_id=p_workbook_id and e.id=v_event_id for update;
  if not found then raise exception 'EVENT_NOT_FOUND'; end if;

  IF v_event.legacy_row ? 'ccCommunityEvent' THEN
    DECLARE
      v_checked jsonb:=public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(p_payload->>'passNumber',''),v_email,v_event_id);
      v_policy text:=v_event.legacy_row->'ccCommunityEvent'->>'policy';
    BEGIN
      IF v_event.public_registration_active IS NOT TRUE THEN RAISE EXCEPTION 'EVENT_INACTIVE'; END IF;
      IF NOT coalesce((v_policy='PASS_SINCE' AND v_checked->>'reason'='COMMUNITY_PASS_SINCE') OR (v_policy='CURRENT_MONTH' AND v_checked->>'status'='ÉRVÉNYES') OR (v_policy='OPEN' AND v_checked->>'reason'='COMMUNITY_OPEN'),false) THEN
        RAISE EXCEPTION 'COMMUNITY_REGISTRATION_NOT_ELIGIBLE';
      END IF;
      p_payload:=jsonb_set(coalesce(p_payload,'{}'::jsonb),'{passStatus}',to_jsonb(v_checked->>'status'),true);
    END;
  END IF;

  if v_event.active is not true or v_event.public_registration_active is not true then raise exception 'EVENT_INACTIVE'; end if;
  if ((v_event.event_date+v_event.start_time) at time zone 'Europe/Budapest')<=now() then raise exception 'EVENT_ALREADY_STARTED'; end if;
  IF v_event.event_date IS NULL OR v_event.start_time IS NULL THEN RAISE EXCEPTION 'EVENT_DATETIME_INVALID'; END IF;
  IF ((v_event.event_date + v_event.start_time) AT TIME ZONE 'Europe/Budapest') <= now() + interval '2 hours' THEN
    RAISE EXCEPTION 'BOOKING_CLOSED_2H';
  END IF;

  if upper(trim(coalesce(p_payload->>'passNumber','')))='SPORT7' and upper(coalesce(v_event.session_type,''))<>'SPORT7' then raise exception 'REGISTRATION_MODE_MISMATCH'; end if;
  if upper(trim(coalesce(p_payload->>'passNumber','')))<>'SPORT7' and upper(coalesce(v_event.session_type,''))='SPORT7' then raise exception 'REGISTRATION_MODE_MISMATCH'; end if;

  if exists(select 1 from public.mass_bookings b where b.source_workbook_id=p_workbook_id and b.event_id=v_event_id and lower(coalesce(b.email,''))=v_email and b.booking_status='AKTÍV') then raise exception 'DUPLICATE_EMAIL_BOOKING'; end if;
  if exists(select 1 from public.mass_waitlist w where w.source_workbook_id=p_workbook_id and w.event_id=v_event_id and lower(coalesce(w.email,''))=v_email and w.waitlist_status in ('VÁRAKOZIK','HELY FELAJÁNLVA') and (w.waitlist_status<>'HELY FELAJÁNLVA' or w.offer_expires_at is null or w.offer_expires_at>now())) then raise exception 'WAITLIST_DUPLICATE_EMAIL'; end if;

  if exists(
    select 1 from public.mass_bookings b join public.mass_events e on e.source_workbook_id=b.source_workbook_id and e.id=b.event_id
    where b.source_workbook_id=p_workbook_id and lower(coalesce(b.email,''))=v_email and b.booking_status='AKTÍV' and b.event_id<>v_event_id and e.event_date=v_event.event_date and e.start_time=v_event.start_time
  ) or exists(
    select 1 from public.mass_waitlist w join public.mass_events e on e.source_workbook_id=w.source_workbook_id and e.id=w.event_id
    where w.source_workbook_id=p_workbook_id and lower(coalesce(w.email,''))=v_email and w.event_id<>v_event_id and w.waitlist_status in ('VÁRAKOZIK','HELY FELAJÁNLVA') and (w.waitlist_status<>'HELY FELAJÁNLVA' or w.offer_expires_at is null or w.offer_expires_at>now()) and e.event_date=v_event.event_date and e.start_time=v_event.start_time
  ) then raise exception 'SAME_SLOT_CONFLICT'; end if;

  select count(*)::integer into v_wait_count from public.mass_waitlist w where w.source_workbook_id=p_workbook_id and w.event_id=v_event_id and w.waitlist_status in ('VÁRAKOZIK','HELY FELAJÁNLVA') and (w.waitlist_status<>'HELY FELAJÁNLVA' or w.offer_expires_at is null or w.offer_expires_at>now());
  if v_wait_count>=5 then raise exception 'WAITLIST_FULL'; end if;

  select count(*)::integer into v_total from public.mass_bookings b where b.source_workbook_id=p_workbook_id and b.event_id=v_event_id and b.booking_status='AKTÍV';
  select count(*)::integer into v_new from public.mass_bookings b where b.source_workbook_id=p_workbook_id and b.event_id=v_event_id and b.booking_status='AKTÍV' and (upper(coalesce(b.capacity_bucket,'')) in ('ÚJ','UJ') or (coalesce(b.capacity_bucket,'')='' and upper(coalesce(b.source,'')) in ('ÚJ WEB','VÁRÓLISTA')));
  select count(*)::integer into v_reserved from public.mass_waitlist w where w.source_workbook_id=p_workbook_id and w.event_id=v_event_id and w.waitlist_status='HELY FELAJÁNLVA' and w.offer_expires_at is not null and w.offer_expires_at>now();

  v_total_limit:=greatest(coalesce(v_event.capacity,0),0);
  v_new_limit:=greatest(case when coalesce(v_event.new_limit,0)>0 then v_event.new_limit else v_total_limit end,0);
  v_waitlist_only:=lower(coalesce(v_event.legacy_row->>'managerWaitlistOnly','false')) in ('true','1','igen','yes');

  if not v_waitlist_only and v_total+v_reserved<v_total_limit and v_new+v_reserved<v_new_limit then
    raise exception 'CAPACITY_AVAILABLE';
  end if;

  insert into public.mass_waitlist(
    id,source_workbook_id,source_row,submitted_at,event_id,name,email,pass_number,pass_status,waitlist_status,offered_at,offer_expires_at,token_hash,note,legacy_row,migration_run_id,updated_at
  ) values(
    v_id,p_workbook_id,null,coalesce(nullif(p_payload->>'submittedAt','')::timestamptz,now()),v_event_id,nullif(trim(coalesce(p_payload->>'name','')),''),v_email,nullif(trim(coalesce(p_payload->>'passNumber','')),''),nullif(trim(coalesce(p_payload->>'passStatus','')),''),'VÁRAKOZIK',null,null,null,nullif(coalesce(p_payload->>'note',''),''),coalesce(p_payload->'legacyRow','{}'::jsonb),'LIVE-B4.1',now()
  );

  select count(*)::integer into v_position from public.mass_waitlist w
  where w.source_workbook_id=p_workbook_id and w.event_id=v_event_id and w.waitlist_status in ('VÁRAKOZIK','HELY FELAJÁNLVA')
    and (w.submitted_at < (select submitted_at from public.mass_waitlist where id=v_id)
      or (w.submitted_at=(select submitted_at from public.mass_waitlist where id=v_id) and w.id<=v_id));

  insert into public.mass_live_write_audit(source_workbook_id,operation,entity_type,entity_id,actor,payload)
  values(p_workbook_id,'create','mass_waitlist',v_id,nullif(trim(p_actor),''),p_payload);

  return jsonb_build_object('ok',true,'waitlistId',v_id,'position',v_position);
end
$function$;
