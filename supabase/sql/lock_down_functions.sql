-- These functions change data with full access to the database, so only allow the secret key (and
-- the database itself, e.g. scheduled jobs) to run them. The website doesn't use any of them.
-- Safe to run more than once.

DO $$
DECLARE
  f regprocedure;
BEGIN
  FOR f IN
    SELECT oid FROM pg_proc
    WHERE pronamespace = 'public'::regnamespace
      AND proname IN ('insert_playground_fast', 'insert_playground_without_triggers',
                      'trigger_events_update', 'update_pending_playground_boundaries')
  LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', f);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', f);
  END LOOP;
END $$;

-- Check: what these functions do and which scheduled jobs exist, to see if any are out of date.
-- Anything that looks like a key is hidden.
WITH found AS (
  SELECT 'function' AS kind, p.proname::text AS name,
         has_function_privilege('anon', p.oid, 'EXECUTE') AS public_can_run, p.prosrc AS code
  FROM pg_proc p
  WHERE p.pronamespace = 'public'::regnamespace
    AND p.proname IN ('insert_playground_fast', 'insert_playground_without_triggers',
                      'trigger_events_update', 'update_pending_playground_boundaries')
  UNION ALL
  SELECT 'scheduled jobs', 'cron', NULL,
         CASE WHEN to_regclass('cron.job') IS NULL THEN 'none'
              ELSE query_to_xml('SELECT jobname, schedule, active, command FROM cron.job', true, true, '')::text END
)
SELECT kind, name, public_can_run,
       regexp_replace(code, '(eyJ|sb_secret_|re_)[A-Za-z0-9_.-]{12,}', '\1HIDDEN', 'g') AS code
FROM found
ORDER BY 1, 2;
