-- LIVE compatible targeted extension of cc_guest_week_v1 (2026-12-01).
-- Retains existing PIN session validation, team-scoped events, RSVP and counting.
-- Exposes only attendee display name, volleyball position and guest indicator (no email or player ID).
CREATE OR REPLACE FUNCTION public.cc_guest_week_v1(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_player uuid; v_week date; v_events jsonb;
begin
  v_player:=private.cc_guest_session_player_v1(p_token);
  v_week:=date_trunc('week',now() at time zone 'Europe/Budapest')::date;
  select coalesce(jsonb_agg(jsonb_build_object(
    'eventId',e.id,'teamId',e.team_id,'teamName',t.name,
    'title',e.title,'startsAt',e.starts_at,'endsAt',e.ends_at,
    'venue',e.venue,'court',e.court,
    'goingCount',(
      select count(*)::int from public.availability av
      join public.players p on p.id=av.player_id and p.active
      where av.event_id=e.id and av.status='going'
        and (
          exists(select 1 from public.team_memberships tm
            where tm.player_id=p.id and tm.team_id=e.team_id and tm.active
              and tm.starts_on<=(e.starts_at at time zone 'Europe/Budapest')::date
              and (tm.ends_on is null or tm.ends_on>=(e.starts_at at time zone 'Europe/Budapest')::date))
          or exists(select 1 from public.cc_guest_profiles_v1 g
            join public.cc_guest_team_access_v1 ga on ga.player_id=g.player_id
            where g.player_id=p.id and g.active and ga.team_id=e.team_id)
        )
    ),
    'roster',(
      select coalesce(jsonb_agg(jsonb_build_object(
        'name',coalesce(nullif(p.display_name,''),p.name),
        'position',coalesce(p.position,''),
        'isGuest',exists(
          select 1 from public.cc_guest_profiles_v1 gp
          join public.cc_guest_team_access_v1 gac on gac.player_id=gp.player_id and gac.team_id=e.team_id
          where gp.player_id=p.id and gp.active
        )
      ) order by
        exists(
          select 1 from public.cc_guest_profiles_v1 gp
          join public.cc_guest_team_access_v1 gac on gac.player_id=gp.player_id and gac.team_id=e.team_id
          where gp.player_id=p.id and gp.active
        ),
        p.name),'[]'::jsonb)
      from public.availability av
      join public.players p on p.id=av.player_id and p.active
      where av.event_id=e.id and av.status='going'
        and (
          exists(select 1 from public.team_memberships tm
            where tm.player_id=p.id and tm.team_id=e.team_id and tm.active
              and tm.starts_on<=(e.starts_at at time zone 'Europe/Budapest')::date
              and (tm.ends_on is null or tm.ends_on>=(e.starts_at at time zone 'Europe/Budapest')::date))
          or exists(select 1 from public.cc_guest_profiles_v1 gp
            join public.cc_guest_team_access_v1 gac on gac.player_id=gp.player_id and gac.team_id=e.team_id
            where gp.player_id=p.id and gp.active)
        )
    ),
    'myStatus',coalesce((select av.status from public.availability av
                       where av.event_id=e.id and av.player_id=v_player),'unknown')
  ) order by e.starts_at),'[]'::jsonb)
  into v_events
  from public.events e
  join public.teams t on t.id=e.team_id and t.active
  join public.cc_guest_team_access_v1 ga on ga.team_id=e.team_id and ga.player_id=v_player
  where e.event_type='training' and e.status='active'
    and (e.starts_at at time zone 'Europe/Budapest')::date>=v_week
    and (e.starts_at at time zone 'Europe/Budapest')::date<v_week+7;
  return jsonb_build_object('weekStart',v_week,'events',v_events);
end $function$
;
