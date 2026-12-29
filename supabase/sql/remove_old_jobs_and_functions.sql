-- Removes scheduled jobs and functions left over from earlier versions of the site:
--   * three daily jobs that called the get-brisbane-events Edge Function, which has been deleted
--     (event_scrapers/scrape_brisbane_events.py on GitHub Actions replaced it)
--   * two playground insert functions that nothing calls (review-playground adds playgrounds now)
-- The update-playground-boundaries job is kept: it fills in the suburb and council area (LGA) of
-- newly approved playgrounds. Safe to run more than once.

DO $$
DECLARE
  old_code text;
BEGIN
  PERFORM cron.unschedule(jobname) FROM cron.job WHERE jobname IN ('brisbane_events_daily', 'update-events-daily');
  DROP FUNCTION IF EXISTS public.trigger_events_update();
  DROP FUNCTION IF EXISTS public.insert_playground_fast(jsonb, double precision, double precision);
  DROP FUNCTION IF EXISTS public.insert_playground_without_triggers(jsonb);

  -- Only remove this one if it does call the deleted Edge Function, or is already gone
  SELECT prosrc INTO old_code FROM pg_proc WHERE oid = to_regprocedure('public.trigger_brisbane_events_update()');
  IF old_code IS NULL OR old_code LIKE '%get-brisbane-events%' THEN
    PERFORM cron.unschedule(jobname) FROM cron.job WHERE jobname = 'update-brisbane-events-daily';
    DROP FUNCTION IF EXISTS public.trigger_brisbane_events_update();
  END IF;
END $$;

-- Check: only update-playground-boundaries should be left
SELECT jobname, schedule, active, command FROM cron.job ORDER BY jobname;
