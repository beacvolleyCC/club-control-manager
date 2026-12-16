-- DRAFT ONLY: do not deploy until complete public Apps Script/Worker and DB regression QA.
-- Current LIVE definitions used as baseline; CREATE OR REPLACE preserves existing ACLs.
-- Recheck baseline before applying. No data migration.
BEGIN;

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
  -- Scoped 2026 year-end exception; never changes monthly pass validity.
  SELECT * INTO v_event FROM public.mass_events WHERE source_workbook_id=p_workbook_id AND id=trim(coalesce(p_event_id,'')) LIMIT 1;
  IF FOUND AND upper(trim(coalesce(v_event.level,'')))='ÉVZÁRÓ KÖZÖS ÜNNEPLÉS' AND v_event.event_date BETWEEN DATE '2026-12-01' AND DATE '2026-12-31' AND upper(trim(coalesce(v_event.session_type,'')))='TÖMEGSPORT' THEN
    IF v_pass IN ('','ELSŐ EDZÉS','VENDÉG','SPORT7') OR v_email='' THEN
      RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',false,'emailMatch',false,'reason','YEAR_END_SEMESTER_PASS_REQUIRED');
    END IF;
    SELECT * INTO v_p FROM public.mass_passes p
    WHERE p.source_workbook_id=p_workbook_id AND public.cc_mass_b43b_norm_pass_v0550b43b(p.pass_number)=v_pass
      AND lower(trim(coalesce(p.email,'')))=v_email
      AND p.purchase_date >= TIMESTAMPTZ '2026-09-01 00:00:00 Europe/Budapest'
      AND p.purchase_date <= now()
      AND p.purchase_date <= ((v_event.event_date+v_event.start_time) AT TIME ZONE 'Europe/Budapest')
    ORDER BY p.purchase_date DESC NULLS LAST,p.source_row DESC NULLS LAST LIMIT 1;
    IF FOUND THEN
      RETURN jsonb_build_object('status','ÉRVÉNYES','found',true,'emailMatch',true,'passNumber',v_pass,'product',coalesce(v_p.product,''),'group',coalesce(v_p.pass_group,''),'canonicalMonth',coalesce(v_p.valid_month,''),'validUntil',to_char(v_event.event_date,'YYYY-MM'),'validityOverride',false,'reason','SEMESTER_PASS_2026');
    END IF;
    RETURN jsonb_build_object('status','ÉRVÉNYTELEN','found',false,'emailMatch',false,'reason','YEAR_END_SEMESTER_PASS_REQUIRED');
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


  -- 2026 year-end only: reject any missing or unmatched historical pass.
  IF upper(trim(coalesce(v_event.level,'')))='ÉVZÁRÓ KÖZÖS ÜNNEPLÉS' AND v_event.event_date BETWEEN DATE '2026-12-01' AND DATE '2026-12-31' AND upper(trim(coalesce(v_event.session_type,'')))='TÖMEGSPORT' THEN
    IF coalesce(public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(p_payload->>'passNumber',''),v_email,v_event_id)->>'reason','') <> 'SEMESTER_PASS_2026' THEN
      RAISE EXCEPTION 'YEAR_END_SEMESTER_PASS_REQUIRED';
    END IF;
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

  -- 2026 year-end only: reject any missing or unmatched historical pass.
  IF upper(trim(coalesce(v_event.level,'')))='ÉVZÁRÓ KÖZÖS ÜNNEPLÉS' AND v_event.event_date BETWEEN DATE '2026-12-01' AND DATE '2026-12-31' AND upper(trim(coalesce(v_event.session_type,'')))='TÖMEGSPORT' THEN
    IF coalesce(public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(p_payload->>'passNumber',''),v_email,v_event_id)->>'reason','') <> 'SEMESTER_PASS_2026' THEN
      RAISE EXCEPTION 'YEAR_END_SEMESTER_PASS_REQUIRED';
    END IF;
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

  -- 2026 year-end only: reject any missing or unmatched historical pass.
  IF upper(trim(coalesce(v_event.level,'')))='ÉVZÁRÓ KÖZÖS ÜNNEPLÉS' AND v_event.event_date BETWEEN DATE '2026-12-01' AND DATE '2026-12-31' AND upper(trim(coalesce(v_event.session_type,'')))='TÖMEGSPORT' THEN
    IF coalesce(public.cc_mass_pass_runtime_check_v0550b43b(p_workbook_id,coalesce(p_payload->>'passNumber',''),v_email,v_event_id)->>'reason','') <> 'SEMESTER_PASS_2026' THEN
      RAISE EXCEPTION 'YEAR_END_SEMESTER_PASS_REQUIRED';
    END IF;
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
COMMIT;
