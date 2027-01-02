-- Combined events feed for the map (called by api/events.js).
-- Paste into the Supabase SQL Editor and run to update the live function.
--
-- Changes (Dec 2026):
--   * playgroups_qld: format datetime_stamp in Brisbane time (was printing UTC, e.g. 10am showed as 12:00am).
--   * brisbane_events: removed the agerange filter. The scraper (event_scrapers/scrape_brisbane_events.py)
--     now decides what is kid-friendly; the old filter hid events tagged Kids + Teens/Adults and every
--     event matched by its age text (~780 of ~1830 events).
--   * all sources: only return events from NOW() onwards (was only capped at +28 days, so stale past
--     events left in a table showed on the map, and DISTINCT ON could pick a past instance).
--   * events_goldcoast: added Gold Coast library events (run create_events_goldcoast.sql first).
--   * events_logan: added Logan library events (run create_events_logan.sql first).
--   * events_scenicrim: added Scenic Rim library events (run create_events_scenicrim.sql first).
--   * events_redland: added Redland City Council events (run create_events_redland.sql first).
--   * events_tweed: added Tweed library events, in NSW time (run create_events_tweed.sql first).
--   * events_moretonbay: added City of Moreton Bay library events (run create_events_moretonbay.sql first).
--   * events_noosa: added Noosa library events (run create_events_noosa.sql first).
--   * events_gympie, events_gladstone, events_mackay: added their library events
--     (run create_events_gympie_gladstone_mackay.sql first).
--   * events_townsville, events_cairns: added their library events (run create_events_townsville_cairns.sql first).
--   * events_stores: added kids' events at Bunnings, IKEA and Apple stores (run create_events_stores.sql first).
--   * events_sunshinecoast: added Sunshine Coast events (run create_events_sunshinecoast.sql first).
--   * events_ipswich: added Ipswich Art Gallery events (run create_events_ipswich.sql first).
--   * Hunter councils, Eventbrite and playgroups_nsw: these store local time labelled as UTC, so compare
--     them with local time too. Their events were staying on the map for 10-11 hours after they started.
--   * brisbane_events: links open the event itself again (the council changed %3d to %3D in its links).
--   * all sources: still one row per event, but later_dates now lists its other dates in the next 28 days.
--   * sources that store local time labelled as UTC: start_datetime is now the real time, so the map's date
--     filter no longer puts afternoon events on the next day.

BEGIN;
DROP FUNCTION IF EXISTS public.get_brisbane_events_with_coords();  -- needed because it returns a new column
CREATE FUNCTION public.get_brisbane_events_with_coords()
 RETURNS TABLE(id uuid, subject text, description text, start_datetime timestamp with time zone, formatteddatetime text, event_type json, agerange json, latitude numeric, longitude numeric, cost text, bookingsrequired text, web_link text, location text, display_category text, later_dates json)
 LANGUAGE plpgsql
 SET search_path = public, pg_temp  -- keeps Supabase's Security Advisor happy; rerunning without it brings the warning back
AS $function$
BEGIN
  RETURN QUERY
  WITH brisbane_events_filtered AS (
    SELECT
      be.id,
      be.subject,
      be.description,
      be.start_datetime,
      COALESCE(
        be.formatteddatetime,
        TO_CHAR(
          be.start_datetime AT TIME ZONE 'Australia/Brisbane',
          'FMDay FMDDth "of" FMMonth, FMHH12:MIam'
        )
      ) AS formatteddatetime,
      be.event_type,
      be.agerange,
      be.latitude,
      be.longitude,
      be.cost,
      be.bookingsrequired,
      CASE
        WHEN be.web_link ~* 'eventid(%3d|=)[0-9]+' THEN  -- the council's own link now only opens its general What's On page
          'https://www.brisbane.qld.gov.au/events/findevent/' ||
          regexp_replace(be.web_link, '.*eventid(?:%3d|=)([0-9]+).*', '\1', 'i')
        ELSE
          be.web_link
      END AS web_link,
      be.location,
      be.display_category
    FROM brisbane_events be
    WHERE be.latitude IS NOT NULL
      AND be.longitude IS NOT NULL
      AND be.start_datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  cessnock_events_filtered AS (
    SELECT
      ce.id,
      ce.name AS subject,
      ce.description,
      (ce.start_date AT TIME ZONE 'UTC') AT TIME ZONE COALESCE(ce.start_timezone, 'Australia/Sydney') AS start_datetime,
      TO_CHAR(ce.start_date, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      ce.latitude,
      ce.longitude,
      ce.minimum_ticket_price AS cost,
      NULL::text AS bookingsrequired,
      ce.url AS web_link,
      ce.venue_address AS location,
      ce.display_category
    FROM events_cessnock ce
    WHERE ce.latitude IS NOT NULL AND ce.longitude IS NOT NULL
      AND ce.start_date BETWEEN ((NOW() AT TIME ZONE COALESCE(ce.start_timezone, 'Australia/Sydney')) AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE COALESCE(ce.start_timezone, 'Australia/Sydney')) AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  newcastle_events_filtered AS (
    SELECT
      nw.id,
      nw.title AS subject,
      NULL::text AS description,
      (nw.start_datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(nw.start_datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      nw.latitude,
      nw.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      nw.url AS web_link,
      nw.location,
      nw.display_category
    FROM events_newcastle nw
    WHERE nw.latitude IS NOT NULL AND nw.longitude IS NOT NULL
      AND nw.start_datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  midcoast_events_filtered AS (
    SELECT
      mc.id,
      mc.title AS subject,
      NULL::text AS description,
      (mc.start_datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(mc.start_datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      mc.latitude,
      mc.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      mc.url AS web_link,
      mc.location,
      mc.display_category
    FROM events_midcoast mc
    WHERE mc.latitude IS NOT NULL AND mc.longitude IS NOT NULL
      AND mc.start_datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  lakemac_events_filtered AS (
    SELECT
      lm.id,
      lm.name AS subject,
      NULL::text AS description,
      (lm.start_date AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      lm.readable_date AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      lm.latitude,
      lm.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      lm.url AS web_link,
      lm.location,
      lm.display_category
    FROM events_lakemac lm
    WHERE lm.latitude IS NOT NULL AND lm.longitude IS NOT NULL
      AND lm.start_date BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  muswellbrook_events_filtered AS (
    SELECT
      mb.id,
      mb.title AS subject,
      NULL::text AS description,
      (mb.datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(mb.datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      mb.latitude,
      mb.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      mb.url AS web_link,
      mb.location,
      mb.display_category
    FROM events_muswellbrook mb
    WHERE mb.latitude IS NOT NULL AND mb.longitude IS NOT NULL
      AND mb.datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  upperhunter_events_filtered AS (
    SELECT
      uh.id,
      uh.title AS subject,
      uh.description,
      (uh.datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(uh.datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      uh.latitude,
      uh.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      uh.url AS web_link,
      uh.location,
      uh.display_category
    FROM events_upperhunter uh
    WHERE uh.latitude IS NOT NULL AND uh.longitude IS NOT NULL
      AND uh.datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  singleton_events_filtered AS (
    SELECT
      sg.id,
      sg.title AS subject,
      sg.description,
      (sg.datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(sg.datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      sg.latitude,
      sg.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      sg.url AS web_link,
      sg.location,
      sg.display_category
    FROM events_singleton sg
    WHERE sg.latitude IS NOT NULL AND sg.longitude IS NOT NULL
      AND sg.datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  portstephens_events_filtered AS (
    SELECT
      ps.id,
      ps.title AS subject,
      ps.description,
      (ps.datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(ps.datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      ps.latitude,
      ps.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      ps.url AS web_link,
      ps.location,
      ps.display_category
    FROM events_portstephens ps
    WHERE ps.latitude IS NOT NULL AND ps.longitude IS NOT NULL
      AND ps.datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  dungog_events_filtered AS (
    SELECT
      dg.id,
      dg.title AS subject,
      NULL::text AS description,
      (dg.datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(dg.datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      dg.latitude,
      dg.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      dg.url AS web_link,
      dg.location,
      dg.display_category
    FROM events_dungog dg
    WHERE dg.latitude IS NOT NULL AND dg.longitude IS NOT NULL
      AND dg.datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  maitland_events_filtered AS (
    SELECT
      mtl.id,
      mtl.title AS subject,
      mtl.description,
      (mtl.datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      TO_CHAR(mtl.datetime, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      mtl.latitude,
      mtl.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      mtl.url AS web_link,
      mtl.location,
      mtl.display_category
    FROM events_maitland mtl
    WHERE mtl.latitude IS NOT NULL AND mtl.longitude IS NOT NULL
      AND mtl.datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  goldcoast_events_filtered AS (
    SELECT
      gc.id,
      gc.title AS subject,
      gc.description,
      gc.datetime AS start_datetime,
      TO_CHAR(gc.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      gc.latitude,
      gc.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      gc.url AS web_link,
      gc.location,
      gc.display_category
    FROM events_goldcoast gc
    WHERE gc.latitude IS NOT NULL AND gc.longitude IS NOT NULL
      AND gc.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  logan_events_filtered AS (
    SELECT
      lg.id,
      lg.title AS subject,
      lg.description,
      lg.datetime AS start_datetime,
      TO_CHAR(lg.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      lg.latitude,
      lg.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      lg.url AS web_link,
      lg.location,
      lg.display_category
    FROM events_logan lg
    WHERE lg.latitude IS NOT NULL AND lg.longitude IS NOT NULL
      AND lg.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  scenicrim_events_filtered AS (
    SELECT
      sr.id,
      sr.title AS subject,
      sr.description,
      sr.datetime AS start_datetime,
      TO_CHAR(sr.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      sr.latitude,
      sr.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      sr.url AS web_link,
      sr.location,
      sr.display_category
    FROM events_scenicrim sr
    WHERE sr.latitude IS NOT NULL AND sr.longitude IS NOT NULL
      AND sr.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  redland_events_filtered AS (
    SELECT
      rd.id,
      rd.title AS subject,
      rd.description,
      rd.datetime AS start_datetime,
      TO_CHAR(rd.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      rd.latitude,
      rd.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      rd.url AS web_link,
      rd.location,
      rd.display_category
    FROM events_redland rd
    WHERE rd.latitude IS NOT NULL AND rd.longitude IS NOT NULL
      AND rd.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  tweed_events_filtered AS (
    SELECT
      tw.id,
      tw.title AS subject,
      tw.description,
      tw.datetime AS start_datetime,
      -- NSW local time, which differs from Queensland's during daylight saving
      TO_CHAR(tw.datetime AT TIME ZONE 'Australia/Sydney', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      tw.latitude,
      tw.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      tw.url AS web_link,
      tw.location,
      tw.display_category
    FROM events_tweed tw
    WHERE tw.latitude IS NOT NULL AND tw.longitude IS NOT NULL
      AND tw.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  moretonbay_events_filtered AS (
    SELECT
      mb.id,
      mb.title AS subject,
      mb.description,
      mb.datetime AS start_datetime,
      TO_CHAR(mb.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      mb.latitude,
      mb.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      mb.url AS web_link,
      mb.location,
      mb.display_category
    FROM events_moretonbay mb
    WHERE mb.latitude IS NOT NULL AND mb.longitude IS NOT NULL
      AND mb.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  noosa_events_filtered AS (
    SELECT
      ns.id,
      ns.title AS subject,
      ns.description,
      ns.datetime AS start_datetime,
      TO_CHAR(ns.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      ns.latitude,
      ns.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      ns.url AS web_link,
      ns.location,
      ns.display_category
    FROM events_noosa ns
    WHERE ns.latitude IS NOT NULL AND ns.longitude IS NOT NULL
      AND ns.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  gympie_events_filtered AS (
    SELECT
      gy.id,
      gy.title AS subject,
      gy.description,
      gy.datetime AS start_datetime,
      TO_CHAR(gy.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      gy.latitude,
      gy.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      gy.url AS web_link,
      gy.location,
      gy.display_category
    FROM events_gympie gy
    WHERE gy.latitude IS NOT NULL AND gy.longitude IS NOT NULL
      AND gy.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  gladstone_events_filtered AS (
    SELECT
      gl.id,
      gl.title AS subject,
      gl.description,
      gl.datetime AS start_datetime,
      TO_CHAR(gl.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      gl.latitude,
      gl.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      gl.url AS web_link,
      gl.location,
      gl.display_category
    FROM events_gladstone gl
    WHERE gl.latitude IS NOT NULL AND gl.longitude IS NOT NULL
      AND gl.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  mackay_events_filtered AS (
    SELECT
      mk.id,
      mk.title AS subject,
      mk.description,
      mk.datetime AS start_datetime,
      TO_CHAR(mk.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      mk.latitude,
      mk.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      mk.url AS web_link,
      mk.location,
      mk.display_category
    FROM events_mackay mk
    WHERE mk.latitude IS NOT NULL AND mk.longitude IS NOT NULL
      AND mk.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  townsville_events_filtered AS (
    SELECT
      tv.id,
      tv.title AS subject,
      tv.description,
      tv.datetime AS start_datetime,
      TO_CHAR(tv.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      tv.latitude,
      tv.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      tv.url AS web_link,
      tv.location,
      tv.display_category
    FROM events_townsville tv
    WHERE tv.latitude IS NOT NULL AND tv.longitude IS NOT NULL
      AND tv.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  cairns_events_filtered AS (
    SELECT
      cn.id,
      cn.title AS subject,
      cn.description,
      cn.datetime AS start_datetime,
      TO_CHAR(cn.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      cn.latitude,
      cn.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      cn.url AS web_link,
      cn.location,
      cn.display_category
    FROM events_cairns cn
    WHERE cn.latitude IS NOT NULL AND cn.longitude IS NOT NULL
      AND cn.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  sunshinecoast_events_filtered AS (
    SELECT
      sc.id,
      sc.title AS subject,
      sc.description,
      sc.datetime AS start_datetime,
      TO_CHAR(sc.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      sc.latitude,
      sc.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      sc.url AS web_link,
      sc.location,
      sc.display_category
    FROM events_sunshinecoast sc
    WHERE sc.latitude IS NOT NULL AND sc.longitude IS NOT NULL
      AND sc.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  ipswich_events_filtered AS (
    SELECT
      ip.id,
      ip.title AS subject,
      ip.description,
      ip.datetime AS start_datetime,
      TO_CHAR(ip.datetime AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      ip.latitude,
      ip.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      ip.url AS web_link,
      ip.location,
      ip.display_category
    FROM events_ipswich ip
    WHERE ip.latitude IS NOT NULL AND ip.longitude IS NOT NULL
      AND ip.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  playgroups_nsw_filtered AS (
    SELECT
      pnsw.id,
      pnsw.name AS subject,
      NULL::text AS description,
      (pnsw.datetime AT TIME ZONE 'UTC') AT TIME ZONE 'Australia/Sydney' AS start_datetime,
      pnsw.date_readable AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      pnsw.latitude,
      pnsw.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      pnsw.url AS web_link,
      pnsw.location,
      pnsw.display_category
    FROM playgroups_nsw pnsw
    WHERE pnsw.latitude IS NOT NULL AND pnsw.longitude IS NOT NULL
      AND pnsw.datetime BETWEEN ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC')
        AND ((NOW() AT TIME ZONE 'Australia/Sydney') AT TIME ZONE 'UTC') + INTERVAL '28 days'
  ),
  playgroups_qld_filtered AS (
    SELECT
      pqld.id,
      pqld.name AS subject,
      pqld.description AS description,
      pqld.datetime_stamp AS start_datetime,
      TO_CHAR(pqld.datetime_stamp AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      pqld.latitude,
      pqld.longitude,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      pqld.url AS web_link,
      pqld.location,
      pqld.display_category
    FROM playgroups_qld pqld
    WHERE pqld.latitude IS NOT NULL AND pqld.longitude IS NOT NULL
      AND pqld.datetime_stamp BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  facebook_events_filtered AS (
    SELECT
      fbe.id::uuid,
      fbe.title::text AS subject,
      NULL::text AS description,
      fbe.date_timestamp::timestamptz AS start_datetime,
      TO_CHAR(fbe.date_timestamp AT TIME ZONE 'Australia/Brisbane', 'FMDay FMDD "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      fbe.latitude::numeric,
      fbe.longitude::numeric,
      NULL::text AS cost,
      NULL::text AS bookingsrequired,
      fbe.url::text AS web_link,
      fbe.location::text,
      fbe.display_category
    FROM events_facebook fbe
    WHERE fbe.latitude IS NOT NULL AND fbe.longitude IS NOT NULL
      AND fbe.date_timestamp BETWEEN NOW() AND NOW() + INTERVAL '28 days'
  ),
  store_events_filtered AS (
    SELECT
      st.id,
      st.title AS subject,
      st.description,
      st.datetime AS start_datetime,
      TO_CHAR(st.datetime AT TIME ZONE st.start_timezone, 'FMDay FMDDth "of" FMMonth, FMHH12:MIam') AS formatteddatetime,
      NULL::json AS event_type,
      NULL::json AS agerange,
      st.latitude,
      st.longitude,
      st.cost,
      st.bookingsrequired,
      st.url AS web_link,
      st.location,
      st.display_category
    FROM events_stores st
    WHERE st.latitude IS NOT NULL AND st.longitude IS NOT NULL
      AND st.datetime BETWEEN NOW() AND (NOW() + INTERVAL '28 days')
  ),
  combined_events AS (
    SELECT 'brisbane_events' AS source, e.* FROM brisbane_events_filtered e
    UNION ALL
    SELECT 'cessnock_events' AS source, e.* FROM cessnock_events_filtered e
    UNION ALL
    SELECT 'newcastle_events' AS source, e.* FROM newcastle_events_filtered e
    UNION ALL
    SELECT 'midcoast_events' AS source, e.* FROM midcoast_events_filtered e
    UNION ALL
    SELECT 'lakemac_events' AS source, e.* FROM lakemac_events_filtered e
    UNION ALL
    SELECT 'muswellbrook_events' AS source, e.* FROM muswellbrook_events_filtered e
    UNION ALL
    SELECT 'upperhunter_events' AS source, e.* FROM upperhunter_events_filtered e
    UNION ALL
    SELECT 'singleton_events' AS source, e.* FROM singleton_events_filtered e
    UNION ALL
    SELECT 'portstephens_events' AS source, e.* FROM portstephens_events_filtered e
    UNION ALL
    SELECT 'dungog_events' AS source, e.* FROM dungog_events_filtered e
    UNION ALL
    SELECT 'maitland_events' AS source, e.* FROM maitland_events_filtered e
    UNION ALL
    SELECT 'goldcoast_events' AS source, e.* FROM goldcoast_events_filtered e
    UNION ALL
    SELECT 'logan_events' AS source, e.* FROM logan_events_filtered e
    UNION ALL
    SELECT 'scenicrim_events' AS source, e.* FROM scenicrim_events_filtered e
    UNION ALL
    SELECT 'redland_events' AS source, e.* FROM redland_events_filtered e
    UNION ALL
    SELECT 'tweed_events' AS source, e.* FROM tweed_events_filtered e
    UNION ALL
    SELECT 'moretonbay_events' AS source, e.* FROM moretonbay_events_filtered e
    UNION ALL
    SELECT 'noosa_events' AS source, e.* FROM noosa_events_filtered e
    UNION ALL
    SELECT 'gympie_events' AS source, e.* FROM gympie_events_filtered e
    UNION ALL
    SELECT 'gladstone_events' AS source, e.* FROM gladstone_events_filtered e
    UNION ALL
    SELECT 'mackay_events' AS source, e.* FROM mackay_events_filtered e
    UNION ALL
    SELECT 'townsville_events' AS source, e.* FROM townsville_events_filtered e
    UNION ALL
    SELECT 'cairns_events' AS source, e.* FROM cairns_events_filtered e
    UNION ALL
    SELECT 'sunshinecoast_events' AS source, e.* FROM sunshinecoast_events_filtered e
    UNION ALL
    SELECT 'ipswich_events' AS source, e.* FROM ipswich_events_filtered e
    UNION ALL
    SELECT 'playgroups_nsw' AS source, e.* FROM playgroups_nsw_filtered e
    UNION ALL
    SELECT 'playgroups_qld' AS source, e.* FROM playgroups_qld_filtered e
    UNION ALL
    SELECT 'facebook_events' AS source, e.* FROM facebook_events_filtered e
    UNION ALL
    SELECT 'store_events' AS source, e.* FROM store_events_filtered e
  ),
  -- One row per event, at its next date, with the rest of its dates in later_dates
  dated_events AS (
    SELECT c.*,
      ROW_NUMBER() OVER same_event AS date_number,
      JSON_AGG(JSON_BUILD_OBJECT('start', c.start_datetime, 'text', c.formatteddatetime, 'link', c.web_link))
        OVER (same_event ROWS BETWEEN 1 FOLLOWING AND UNBOUNDED FOLLOWING) AS later_dates
    FROM combined_events c
    WINDOW same_event AS (PARTITION BY c.source, c.subject, c.location ORDER BY c.start_datetime)
  )
  SELECT d.id, d.subject, d.description, d.start_datetime, d.formatteddatetime, d.event_type, d.agerange,
    d.latitude, d.longitude, d.cost, d.bookingsrequired, d.web_link, d.location, d.display_category, d.later_dates
  FROM dated_events d
  WHERE d.date_number = 1
  ORDER BY d.start_datetime ASC;
END;
$function$;
GRANT EXECUTE ON FUNCTION public.get_brisbane_events_with_coords() TO anon, authenticated, service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;

-- Check: events on the map, and how many of them have later dates
SELECT count(*) AS events, count(later_dates) AS with_later_dates FROM public.get_brisbane_events_with_coords();
