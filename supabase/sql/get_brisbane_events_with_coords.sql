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
--   * events_sunshinecoast: added Sunshine Coast events (run create_events_sunshinecoast.sql first).
--   * events_ipswich: added Ipswich Art Gallery events (run create_events_ipswich.sql first).
--   * Hunter councils, Eventbrite and playgroups_nsw: these store local time labelled as UTC, so compare
--     them with local time too. Their events were staying on the map for 10-11 hours after they started.
--   * brisbane_events: links open the event itself again (the council changed %3d to %3D in its links).

CREATE OR REPLACE FUNCTION public.get_brisbane_events_with_coords()
 RETURNS TABLE(id uuid, subject text, description text, start_datetime timestamp with time zone, formatteddatetime text, event_type json, agerange json, latitude numeric, longitude numeric, cost text, bookingsrequired text, web_link text, location text, display_category text)
 LANGUAGE plpgsql
 SET search_path = public, pg_temp  -- keeps Supabase's Security Advisor happy; rerunning without it brings the warning back
AS $function$
BEGIN
  RETURN QUERY
  WITH brisbane_events_filtered AS (
    SELECT DISTINCT ON (be.subject, be.location)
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
    ORDER BY be.subject, be.location, be.start_datetime ASC
  ),
  cessnock_events_filtered AS (
    SELECT DISTINCT ON (ce.name, ce.venue_address)
      ce.id,
      ce.name AS subject,
      ce.description,
      ce.start_date AS start_datetime,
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
    ORDER BY ce.name, ce.venue_address, ce.start_date ASC
  ),
  newcastle_events_filtered AS (
    SELECT DISTINCT ON (nw.title, nw.location)
      nw.id,
      nw.title AS subject,
      NULL::text AS description,
      nw.start_datetime,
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
    ORDER BY nw.title, nw.location, nw.start_datetime ASC
  ),
  midcoast_events_filtered AS (
    SELECT DISTINCT ON (mc.title, mc.location)
      mc.id,
      mc.title AS subject,
      NULL::text AS description,
      mc.start_datetime,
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
    ORDER BY mc.title, mc.location, mc.start_datetime ASC
  ),
  lakemac_events_filtered AS (
    SELECT DISTINCT ON (lm.name, lm.location)
      lm.id,
      lm.name AS subject,
      NULL::text AS description,
      lm.start_date AS start_datetime,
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
    ORDER BY lm.name, lm.location, lm.start_date ASC
  ),
  muswellbrook_events_filtered AS (
    SELECT DISTINCT ON (mb.title, mb.location)
      mb.id,
      mb.title AS subject,
      NULL::text AS description,
      mb.datetime AS start_datetime,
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
    ORDER BY mb.title, mb.location, mb.datetime ASC
  ),
  upperhunter_events_filtered AS (
    SELECT DISTINCT ON (uh.title, uh.location)
      uh.id,
      uh.title AS subject,
      uh.description,
      uh.datetime AS start_datetime,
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
    ORDER BY uh.title, uh.location, uh.datetime ASC
  ),
  singleton_events_filtered AS (
    SELECT DISTINCT ON (sg.title, sg.location)
      sg.id,
      sg.title AS subject,
      sg.description,
      sg.datetime AS start_datetime,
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
    ORDER BY sg.title, sg.location, sg.datetime ASC
  ),
  portstephens_events_filtered AS (
    SELECT DISTINCT ON (ps.title, ps.location)
      ps.id,
      ps.title AS subject,
      ps.description,
      ps.datetime AS start_datetime,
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
    ORDER BY ps.title, ps.location, ps.datetime ASC
  ),
  dungog_events_filtered AS (
    SELECT DISTINCT ON (dg.title, dg.location)
      dg.id,
      dg.title AS subject,
      NULL::text AS description,
      dg.datetime AS start_datetime,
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
    ORDER BY dg.title, dg.location, dg.datetime ASC
  ),
  maitland_events_filtered AS (
    SELECT DISTINCT ON (mtl.title, mtl.location)
      mtl.id,
      mtl.title AS subject,
      mtl.description,
      mtl.datetime AS start_datetime,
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
    ORDER BY mtl.title, mtl.location, mtl.datetime ASC
  ),
  goldcoast_events_filtered AS (
    SELECT DISTINCT ON (gc.title, gc.location)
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
    ORDER BY gc.title, gc.location, gc.datetime ASC
  ),
  logan_events_filtered AS (
    SELECT DISTINCT ON (lg.title, lg.location)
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
    ORDER BY lg.title, lg.location, lg.datetime ASC
  ),
  scenicrim_events_filtered AS (
    SELECT DISTINCT ON (sr.title, sr.location)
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
    ORDER BY sr.title, sr.location, sr.datetime ASC
  ),
  redland_events_filtered AS (
    SELECT DISTINCT ON (rd.title, rd.location)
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
    ORDER BY rd.title, rd.location, rd.datetime ASC
  ),
  tweed_events_filtered AS (
    SELECT DISTINCT ON (tw.title, tw.location)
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
    ORDER BY tw.title, tw.location, tw.datetime ASC
  ),
  moretonbay_events_filtered AS (
    SELECT DISTINCT ON (mb.title, mb.location)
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
    ORDER BY mb.title, mb.location, mb.datetime ASC
  ),
  noosa_events_filtered AS (
    SELECT DISTINCT ON (ns.title, ns.location)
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
    ORDER BY ns.title, ns.location, ns.datetime ASC
  ),
  sunshinecoast_events_filtered AS (
    SELECT DISTINCT ON (sc.title, sc.location)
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
    ORDER BY sc.title, sc.location, sc.datetime ASC
  ),
  ipswich_events_filtered AS (
    SELECT DISTINCT ON (ip.title, ip.location)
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
    ORDER BY ip.title, ip.location, ip.datetime ASC
  ),
  playgroups_nsw_filtered AS (
    SELECT DISTINCT ON (pnsw.name, pnsw.location)
      pnsw.id,
      pnsw.name AS subject,
      NULL::text AS description,
      pnsw.datetime AS start_datetime,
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
    ORDER BY pnsw.name, pnsw.location, pnsw.datetime ASC
  ),
  playgroups_qld_filtered AS (
    SELECT DISTINCT ON (pqld.name, pqld.location)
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
    ORDER BY pqld.name, pqld.location, pqld.datetime_stamp ASC
  ),
  facebook_events_filtered AS (
    SELECT DISTINCT ON (fbe.title, fbe.location)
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
    ORDER BY fbe.title, fbe.location, fbe.date_timestamp ASC
  ),
  combined_events AS (
    SELECT * FROM brisbane_events_filtered
    UNION ALL
    SELECT * FROM cessnock_events_filtered
    UNION ALL
    SELECT * FROM newcastle_events_filtered
    UNION ALL
    SELECT * FROM midcoast_events_filtered
    UNION ALL
    SELECT * FROM lakemac_events_filtered
    UNION ALL
    SELECT * FROM muswellbrook_events_filtered
    UNION ALL
    SELECT * FROM upperhunter_events_filtered
    UNION ALL
    SELECT * FROM singleton_events_filtered
    UNION ALL
    SELECT * FROM portstephens_events_filtered
    UNION ALL
    SELECT * FROM dungog_events_filtered
    UNION ALL
    SELECT * FROM maitland_events_filtered
    UNION ALL
    SELECT * FROM goldcoast_events_filtered
    UNION ALL
    SELECT * FROM logan_events_filtered
    UNION ALL
    SELECT * FROM scenicrim_events_filtered
    UNION ALL
    SELECT * FROM redland_events_filtered
    UNION ALL
    SELECT * FROM tweed_events_filtered
    UNION ALL
    SELECT * FROM moretonbay_events_filtered
    UNION ALL
    SELECT * FROM noosa_events_filtered
    UNION ALL
    SELECT * FROM sunshinecoast_events_filtered
    UNION ALL
    SELECT * FROM ipswich_events_filtered
    UNION ALL
    SELECT * FROM playgroups_nsw_filtered
    UNION ALL
    SELECT * FROM playgroups_qld_filtered
    UNION ALL
    SELECT * FROM facebook_events_filtered
  )
  SELECT * FROM combined_events
  ORDER BY start_datetime ASC;
END;
$function$;
