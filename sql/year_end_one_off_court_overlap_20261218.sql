CREATE OR REPLACE FUNCTION public.cc_mass_event_conflicts_v0550b42(p_workbook_id text, p_payload jsonb, p_exclude_event_id text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
with target as (
  select
    nullif(p_payload->>'eventDate','')::date as event_date,
    nullif(p_payload->>'startTime','')::time as start_time,
    nullif(p_payload->>'endTime','')::time as end_time,
    lower(trim(coalesce(p_payload->>'teamId',''))) as team_id,
    lower(trim(coalesce(p_payload->>'court',''))) as court_text,
    substring(lower(trim(coalesce(p_payload->>'court',''))) from '([1-9])') as court_digit
),
mass_matches as (
  select
    e.id::text as training_id,
    e.event_date,
    e.start_time,
    e.end_time,
    coalesce(e.court,'') as court,
    coalesce(e.team_id,'') as team_id,
    coalesce(e.event_type,'EDZÉS') as event_type,
    (
      (
        (select court_digit from target) <> ''
        and substring(lower(coalesce(e.court,'')) from '([1-9])') = (select court_digit from target)
      )
      or (
        coalesce((select court_digit from target),'') = ''
        and lower(trim(coalesce(e.court,''))) = (select court_text from target)
        and (select court_text from target) <> ''
      )
    ) as court_conflict,
    (
      (select team_id from target) <> ''
      and lower(trim(coalesce(e.team_id,''))) = (select team_id from target)
    ) as team_conflict,
    false as home_match_missing_court
  from public.mass_events e, target t
  where e.source_workbook_id=p_workbook_id
    and e.active is true
    and e.id<>coalesce(p_exclude_event_id,'')
    and e.event_date=t.event_date
    and e.start_time<t.end_time
    and t.start_time<e.end_time
),
competition_candidates as (
  select
    e.id::text as training_id,
    (e.starts_at at time zone 'Europe/Budapest')::date as event_date,
    (e.starts_at at time zone 'Europe/Budapest')::time as start_time,
    (coalesce(
      e.ends_at,
      e.starts_at + case when lower(coalesce(e.event_type,''))='match' then interval '150 minutes' else interval '120 minutes' end
    ) at time zone 'Europe/Budapest')::time as end_time,
    coalesce(e.court,'') as court,
    e.team_id::text as team_id,
    coalesce(e.event_type,'training') as event_type,
    lower(trim(coalesce(e.home_away,''))) as home_away,
    exists (
      select 1 from public.events m
      where m.team_id=e.team_id
        and lower(coalesce(m.event_type,''))='match'
        and lower(coalesce(m.status,'active'))<>'cancelled'
        and (m.starts_at at time zone 'Europe/Budapest')::date=(e.starts_at at time zone 'Europe/Budapest')::date
    ) as has_match_same_day,
    exists (
      select 1 from public.events m
      where m.team_id=e.team_id
        and lower(coalesce(m.event_type,''))='match'
        and lower(coalesce(m.status,'active'))<>'cancelled'
        and lower(trim(coalesce(m.home_away,''))) in ('home','hazai')
        and nullif(trim(coalesce(m.court,'')),'') is null
        and (m.starts_at at time zone 'Europe/Budapest')::date=(e.starts_at at time zone 'Europe/Budapest')::date
    ) as home_match_missing_court
  from public.events e, target t
  where lower(coalesce(e.status,'active'))<>'cancelled'
    and (e.starts_at at time zone 'Europe/Budapest')::date=t.event_date
),
competition_blockers as (
  select
    c.training_id,c.event_date,c.start_time,c.end_time,c.court,c.team_id,c.event_type,
    true as court_conflict,
    false as team_conflict,
    c.home_match_missing_court
  from competition_candidates c, target t
  where
    -- Resource semantics: ordinary training; or conservative old training slot
    -- when a HOME match has no explicit court; or explicit-court HOME match.
    (
      (
        lower(coalesce(c.event_type,''))='training'
        and (c.has_match_same_day is false or c.home_match_missing_court is true)
      )
      or (
        lower(coalesce(c.event_type,''))='match'
        and c.home_away in ('home','hazai')
        and nullif(trim(c.court),'') is not null
      )
    )
    and c.start_time<t.end_time
    and t.start_time<c.end_time
    and (
      (
        t.court_digit<>''
        and substring(lower(coalesce(c.court,'')) from '([1-9])')=t.court_digit
      )
      or (
        coalesce(t.court_digit,'')=''
        and lower(trim(coalesce(c.court,'')))=t.court_text
        and t.court_text<>''
      )
    )
),
all_matches as (
  select m.* from mass_matches m
  where (m.court_conflict or m.team_conflict)
    and not coalesce((
      -- One-off authorized shared-court celebration, 18 December 2026.
      m.training_id='20261218-EDZ-01'
      and m.event_date=date '2026-12-18'
      and m.start_time=time '18:30' and m.end_time=time '20:00'
      and lower(trim(m.court))='3. pálya'
      and m.court_conflict and not m.team_conflict
      and (select event_date from target)=date '2026-12-18'
      and (select court_digit from target)='3'
      and (select start_time from target)>=time '18:30'
      and (select end_time from target)<=time '22:00'
      and upper(trim(coalesce(p_payload->>'sessionType','')))='TÖMEGSPORT'
      and p_payload->'communityEvent'->>'policy'='PASS_SINCE'
      and p_payload->'communityEvent'->>'since'='2026-09-01'
      and nullif(p_payload->>'seriesId','') is null
      and nullif(p_payload->>'recurrenceRule','') is null
      and not exists (
        select 1 from public.mass_events ce
        where ce.source_workbook_id=p_workbook_id
          and ce.event_date=date '2026-12-18'
          and substring(lower(coalesce(ce.court,'')) from '([1-9])')='3'
          and ce.legacy_row ? 'ccCommunityEvent'
          and ce.id<>coalesce(p_exclude_event_id,'')
      )
    ),false)
  union all
  select * from competition_blockers
)
select coalesce(jsonb_agg(
  jsonb_build_object(
    'trainingId',training_id,
    'date',to_char(event_date,'YYYY-MM-DD'),
    'start',to_char(start_time,'HH24:MI'),
    'end',to_char(end_time,'HH24:MI'),
    'court',court,
    'teamId',team_id,
    'eventType',event_type,
    'reason',
      case
        when home_match_missing_court and lower(coalesce(event_type,''))='training'
          then 'hazai meccs – pálya nincs megadva (biztonsági foglalás)'
        when court_conflict and team_conflict then 'csapat- és pályaütközés'
        when court_conflict and lower(coalesce(event_type,'')) in ('training','match')
             and team_id ~ '^[0-9a-f-]{36}$'
          then 'pályaütközés · versenysport'
        when court_conflict then 'pályaütközés'
        when team_conflict then 'csapatütközés'
        else ''
      end
  ) order by event_date,start_time,training_id
),'[]'::jsonb)
from all_matches;
$function$;
