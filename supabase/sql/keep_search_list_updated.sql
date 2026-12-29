-- The website's search uses a saved copy of the playground list (playgrounds_search_mv), and nothing
-- was updating it, so new and edited playgrounds didn't show up. This updates it now and every hour.
-- Also deletes drop_all_playground_tables(), an unused function that deletes the whole playground map.
-- Safe to run more than once.

REFRESH MATERIALIZED VIEW public.playgrounds_search_mv;

SELECT cron.schedule('refresh-playground-search', '5 * * * *', 'REFRESH MATERIALIZED VIEW public.playgrounds_search_mv');

DROP FUNCTION IF EXISTS public.drop_all_playground_tables();

-- Check: the two numbers should match, and two scheduled jobs should be listed
SELECT (SELECT count(*) FROM public.playgrounds_main) AS playgrounds,
       (SELECT count(*) FROM public.playgrounds_search_mv) AS in_search,
       (SELECT string_agg(jobname, ', ' ORDER BY jobname) FROM cron.job) AS scheduled_jobs;
