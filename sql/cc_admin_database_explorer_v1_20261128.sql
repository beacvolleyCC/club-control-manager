-- Club Control Manager: admin-only read-only database browser.
-- Strict allow-list of public tables/columns, no credential/token/hash access,
-- server-side sorting and multi-filter pagination; no direct client table grants.
CREATE OR REPLACE FUNCTION public.cc_admin_db_catalog_v1()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=''
AS $f$
BEGIN
  IF NOT private.cc_manager_can_v1('settings','edit',null) THEN
    RAISE EXCEPTION 'ADMIN_DATABASE_PERMISSION_DENIED' USING ERRCODE='42501';
  END IF;
  RETURN '[{"key":"players","label":"Játékosok","columns":[{"key":"id","label":"ID","type":"uuid"},{"key":"name","label":"Név","type":"text"},{"key":"display_name","label":"Megjelenített név","type":"text"},{"key":"email","label":"E-mail","type":"text"},{"key":"position","label":"Poszt","type":"text"},{"key":"jersey_no","label":"Mezszám","type":"number"},{"key":"player_kind","label":"Típus","type":"text"},{"key":"active","label":"Aktív","type":"bool"},{"key":"created_at","label":"Létrehozva","type":"date"}]},{"key":"teams","label":"Csapatok","columns":[{"key":"id","label":"ID","type":"uuid"},{"key":"name","label":"Csapat","type":"text"},{"key":"season","label":"Szezon","type":"text"},{"key":"coaches","label":"Edzők","type":"text"},{"key":"active","label":"Aktív","type":"bool"},{"key":"default_court","label":"Pálya","type":"text"},{"key":"created_at","label":"Létrehozva","type":"date"}]},{"key":"events","label":"Versenysport események","columns":[{"key":"id","label":"ID","type":"uuid"},{"key":"team_id","label":"Csapat ID","type":"uuid"},{"key":"event_type","label":"Típus","type":"text"},{"key":"title","label":"Név","type":"text"},{"key":"starts_at","label":"Kezdés","type":"date"},{"key":"ends_at","label":"Vége","type":"date"},{"key":"court","label":"Pálya","type":"text"},{"key":"venue","label":"Helyszín","type":"text"},{"key":"status","label":"Állapot","type":"text"}]},{"key":"availability","label":"Részvételi jelzések","columns":[{"key":"event_id","label":"Esemény ID","type":"uuid"},{"key":"player_id","label":"Játékos ID","type":"uuid"},{"key":"status","label":"Jelentkezés","type":"text"},{"key":"attendance_status","label":"Jelenlét","type":"text"},{"key":"created_at","label":"Létrehozva","type":"date"}]},{"key":"team_memberships","label":"Csapattagságok","columns":[{"key":"id","label":"ID","type":"uuid"},{"key":"team_id","label":"Csapat ID","type":"uuid"},{"key":"player_id","label":"Játékos ID","type":"uuid"},{"key":"active","label":"Aktív","type":"bool"},{"key":"starts_on","label":"Kezdés","type":"date"},{"key":"ends_on","label":"Vége","type":"date"}]},{"key":"mass_events","label":"Tömegsport edzések","columns":[{"key":"id","label":"ID","type":"text"},{"key":"event_date","label":"Dátum","type":"date"},{"key":"start_time","label":"Kezdés","type":"text"},{"key":"level","label":"Szint","type":"text"},{"key":"court","label":"Pálya","type":"text"},{"key":"capacity","label":"Kapacitás","type":"number"},{"key":"active","label":"Aktív","type":"bool"},{"key":"session_type","label":"Alkalom","type":"text"}]},{"key":"mass_bookings","label":"Tömegsport foglalások","columns":[{"key":"id","label":"ID","type":"text"},{"key":"event_id","label":"Edzés ID","type":"text"},{"key":"name","label":"Név","type":"text"},{"key":"email","label":"E-mail","type":"text"},{"key":"pass_number","label":"Bérlet","type":"text"},{"key":"booking_status","label":"Foglalás","type":"text"},{"key":"pass_status","label":"Bérletállapot","type":"text"},{"key":"attendance","label":"Jelenlét","type":"text"},{"key":"submitted_at","label":"Jelentkezett","type":"date"}]},{"key":"mass_waitlist","label":"Várólista","columns":[{"key":"id","label":"ID","type":"text"},{"key":"event_id","label":"Edzés ID","type":"text"},{"key":"name","label":"Név","type":"text"},{"key":"email","label":"E-mail","type":"text"},{"key":"waitlist_status","label":"Állapot","type":"text"},{"key":"offered_at","label":"Felajánlva","type":"date"},{"key":"offer_expires_at","label":"Lejárat","type":"date"}]},{"key":"cc_guest_profiles_v1","label":"Vendégprofilok","columns":[{"key":"player_id","label":"Játékos ID","type":"uuid"},{"key":"active","label":"Aktív","type":"bool"},{"key":"note","label":"Megjegyzés","type":"text"},{"key":"created_at","label":"Létrehozva","type":"date"}]},{"key":"cc_guest_team_access_v1","label":"Vendég-csapat-hozzáférések","columns":[{"key":"player_id","label":"Vendég ID","type":"uuid"},{"key":"team_id","label":"Csapat ID","type":"uuid"}]}]'::jsonb;
END $f$;

CREATE OR REPLACE FUNCTION public.cc_admin_db_rows_v1(
  p_table text,
  p_sort text DEFAULT NULL,
  p_desc boolean DEFAULT false,
  p_filters jsonb DEFAULT '[]'::jsonb,
  p_limit integer DEFAULT 25,
  p_offset integer DEFAULT 0
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=''
AS $f$
DECLARE
  v_catalog jsonb;
  v_table jsonb;
  v_column jsonb;
  v_filter jsonb;
  v_column_name text;
  v_filter_type text;
  v_operator text;
  v_value text;
  v_sql text;
  v_source text;
  v_where text := ' WHERE true';
  v_sort text;
  v_order text;
  v_total bigint;
  v_rows jsonb;
BEGIN
  -- Catalog verifies the actual signed-in manager's global Settings edit permission.
  v_catalog := public.cc_admin_db_catalog_v1();
  SELECT entry.value INTO v_table
    FROM jsonb_array_elements(v_catalog) AS entry(value)
    WHERE entry.value->>'key' = p_table;
  IF v_table IS NULL THEN RAISE EXCEPTION 'ADMIN_DATABASE_TABLE_DENIED' USING ERRCODE='42501'; END IF;
  IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
     OR p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 100000 THEN
    RAISE EXCEPTION 'ADMIN_DATABASE_PAGE_INVALID';
  END IF;
  IF p_filters IS NULL OR jsonb_typeof(p_filters) <> 'array'
    OR jsonb_array_length(p_filters)>5 THEN
    RAISE EXCEPTION 'ADMIN_DATABASE_FILTERS_INVALID';
  END IF;
  v_sort:=coalesce(nullif(p_sort,''),v_table->'columns'->0->>'key');
  SELECT col.value INTO v_column FROM jsonb_array_elements(v_table->'columns') col(value)
    WHERE col.value->>'key'=v_sort;
  IF v_column IS NULL THEN RAISE EXCEPTION 'ADMIN_DATABASE_SORT_DENIED' USING ERRCODE='42501'; END IF;

  v_source := CASE p_table
    when 'players' then 'select "id", "name", "display_name", "email", "position", "jersey_no", "player_kind", "active", "created_at" from public.players'
    when 'teams' then 'select "id", "name", "season", "coaches", "active", "default_court", "created_at" from public.teams'
    when 'events' then 'select "id", "team_id", "event_type", "title", "starts_at", "ends_at", "court", "venue", "status" from public.events'
    when 'availability' then 'select "event_id", "player_id", "status", "attendance_status", "created_at" from public.availability'
    when 'team_memberships' then 'select "id", "team_id", "player_id", "active", "starts_on", "ends_on" from public.team_memberships'
    when 'mass_events' then 'select "id", "event_date", "start_time", "level", "court", "capacity", "active", "session_type" from public.mass_events'
    when 'mass_bookings' then 'select "id", "event_id", "name", "email", "pass_number", "booking_status", "pass_status", "attendance", "submitted_at" from public.mass_bookings'
    when 'mass_waitlist' then 'select "id", "event_id", "name", "email", "waitlist_status", "offered_at", "offer_expires_at" from public.mass_waitlist'
    when 'cc_guest_profiles_v1' then 'select "player_id", "active", "note", "created_at" from public.cc_guest_profiles_v1'
    when 'cc_guest_team_access_v1' then 'select "player_id", "team_id" from public.cc_guest_team_access_v1'
    ELSE NULL END;
  IF v_source IS NULL THEN RAISE EXCEPTION 'ADMIN_DATABASE_TABLE_DENIED' USING ERRCODE='42501'; END IF;

  FOR v_filter IN SELECT value FROM jsonb_array_elements(p_filters) item(value) LOOP
    IF jsonb_typeof(v_filter) <> 'object' THEN RAISE EXCEPTION 'ADMIN_DATABASE_FILTER_INVALID'; END IF;
    v_column_name := v_filter->>'field';
    v_operator := v_filter->>'op';
    v_value := v_filter->>'value';
    SELECT col.value INTO v_column FROM jsonb_array_elements(v_table->'columns') col(value)
      WHERE col.value->>'key'=v_column_name;
    IF v_column IS NULL THEN RAISE EXCEPTION 'ADMIN_DATABASE_COLUMN_DENIED' USING ERRCODE='42501'; END IF;
    v_filter_type:=v_column->>'type';
    IF v_operator IN ('empty','not_empty') THEN
      IF v_operator='empty' THEN
        v_where:=v_where||format(' AND (x.%I IS NULL OR btrim(x.%I::text)='''')',v_column_name,v_column_name);
      ELSE
        v_where:=v_where||format(' AND x.%I IS NOT NULL AND btrim(x.%I::text)<>''''',v_column_name,v_column_name);
      END IF;
    ELSIF v_value IS NULL OR length(v_value)>200 THEN
      RAISE EXCEPTION 'ADMIN_DATABASE_VALUE_INVALID';
    ELSIF v_operator='contains' THEN
      v_where:=v_where||format(' AND x.%I::text ILIKE %L',v_column_name,'%'||v_value||'%');
    ELSIF v_operator IN ('eq','neq') THEN
      v_where:=v_where||format(' AND x.%I::text %s %L',
        v_column_name,CASE WHEN v_operator='eq' THEN '=' ELSE '<>' END,v_value);
    ELSIF v_operator IN ('gt','gte','lt','lte') AND v_filter_type IN ('number','date') THEN
      v_where:=v_where||format(' AND x.%I %s %L::%s',
        v_column_name,CASE v_operator WHEN 'gt' THEN '>' WHEN 'gte' THEN '>=' WHEN 'lt' THEN '<' ELSE '<=' END,
        v_value,CASE WHEN v_filter_type='number' THEN 'numeric' ELSE 'timestamptz' END);
    ELSE
      RAISE EXCEPTION 'ADMIN_DATABASE_OPERATOR_DENIED';
    END IF;
  END LOOP;
  v_order:=format(' ORDER BY x.%I %s NULLS LAST',
    v_sort,CASE WHEN coalesce(p_desc,false) THEN 'DESC' ELSE 'ASC' END);
  -- Both count and data are restricted to the same fixed safe projection.
  EXECUTE 'SELECT count(*) FROM ('||v_source||') x'||v_where INTO v_total;
  v_sql:='SELECT coalesce(jsonb_agg(to_jsonb(paged)),''[]''::jsonb) FROM ('||
    'SELECT * FROM ('||v_source||') x'||v_where||v_order||
    format(' LIMIT %s OFFSET %s',p_limit,p_offset)||') paged';
  EXECUTE v_sql INTO v_rows;
  RETURN jsonb_build_object('total',v_total,'rows',coalesce(v_rows,'[]'::jsonb),
    'limit',p_limit,'offset',p_offset);
END $f$;

REVOKE ALL ON FUNCTION public.cc_admin_db_catalog_v1() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.cc_admin_db_rows_v1(text,text,boolean,jsonb,integer,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cc_admin_db_catalog_v1() TO authenticated;
GRANT EXECUTE ON FUNCTION public.cc_admin_db_rows_v1(text,text,boolean,jsonb,integer,integer) TO authenticated;
