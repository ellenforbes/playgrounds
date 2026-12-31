-- Read-only: changes nothing. Lists every table in the public schema with its size and whatever inside
-- Supabase uses it (views, functions, scheduled jobs, linked tables). Uses in the website and the GitHub
-- jobs can't be seen from here, so check those too before deleting a table.

SELECT c.relname AS table_name,
       (xpath('/row/n/text()', query_to_xml(format('SELECT count(*) AS n FROM public.%I', c.relname), false, true, '')))[1]::text::bigint AS row_count,
       pg_size_pretty(pg_total_relation_size(c.oid)) AS size,
       (SELECT string_agg(DISTINCT v.relname, ', ')
          FROM pg_depend d JOIN pg_rewrite r ON r.oid = d.objid JOIN pg_class v ON v.oid = r.ev_class
         WHERE d.classid = 'pg_rewrite'::regclass AND d.refobjid = c.oid AND v.oid <> c.oid) AS used_by_views,
       (SELECT string_agg(DISTINCT p.proname, ', ')
          FROM pg_proc p WHERE p.pronamespace = 'public'::regnamespace AND p.prosrc ~* ('\m' || c.relname || '\M')) AS used_by_functions,
       (SELECT string_agg(j.jobname, ', ') FROM cron.job j WHERE j.command ~* ('\m' || c.relname || '\M')) AS used_by_jobs,
       (SELECT string_agg(DISTINCT f.conrelid::regclass::text, ', ')
          FROM pg_constraint f WHERE f.contype = 'f' AND f.confrelid = c.oid AND f.conrelid <> c.oid) AS linked_from
FROM pg_class c
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r', 'p')
ORDER BY (c.relname LIKE 'events_%'), c.relname;
