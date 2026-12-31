-- Removes things nothing uses any more:
--   * abs_sa_playground_lookup and its three statistics functions (the statistics page now reads
--     playground_sa2, which the "Update Statistics Areas" job fills)
--   * three functions that listed the shade, fencing and parking options (the map builds its own lists)
-- Can't be undone. Stops without deleting anything if playground_sa2 isn't filled, or if another function,
-- view or scheduled job still uses one of these. Safe to run more than once.

DO $$
DECLARE
  old_functions text[] := ARRAY['get_playground_stats_by_lga', 'get_playground_stats_by_sa2', 'get_sa2_codes_for_lgas',
                                'get_all_shade_options', 'get_all_fencing_options', 'get_all_parking_options'];
  mentions text := '\m(abs_sa_playground_lookup|' || array_to_string(old_functions, '|') || ')\M';
  users text;
  f regprocedure;
BEGIN
  IF (SELECT count(*) FROM public.playground_sa2) < 3000 THEN
    RAISE EXCEPTION 'playground_sa2 is not filled yet, so nothing was deleted';
  END IF;

  SELECT string_agg(name, ', ') INTO users FROM (
    SELECT proname::text AS name FROM pg_proc
     WHERE pronamespace = 'public'::regnamespace AND proname <> ALL (old_functions) AND prosrc ~* mentions
    UNION ALL
    SELECT jobname::text FROM cron.job WHERE command ~* mentions
  ) u;
  IF users IS NOT NULL THEN
    RAISE EXCEPTION 'Still used by: %. Nothing was deleted', users;
  END IF;

  FOR f IN SELECT oid::regprocedure FROM pg_proc
            WHERE pronamespace = 'public'::regnamespace AND proname = ANY (old_functions)
  LOOP
    EXECUTE format('DROP FUNCTION %s', f);  -- refuses if a view or trigger uses it
  END LOOP;

  DROP TABLE IF EXISTS public.abs_sa_playground_lookup;
END $$;

-- Check: both should be 0
SELECT (SELECT count(*) FROM pg_class WHERE relnamespace = 'public'::regnamespace AND relname = 'abs_sa_playground_lookup') AS old_table,
       (SELECT count(*) FROM pg_proc WHERE pronamespace = 'public'::regnamespace
          AND proname IN ('get_playground_stats_by_lga', 'get_playground_stats_by_sa2', 'get_sa2_codes_for_lgas',
                          'get_all_shade_options', 'get_all_fencing_options', 'get_all_parking_options')) AS old_functions;
