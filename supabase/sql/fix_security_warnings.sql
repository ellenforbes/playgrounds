-- Clears the Security Advisor warnings that are worth fixing. Everything the website does goes
-- through the secret key or the submit-playground function, except uploading photos and reading the
-- childcare layer, and this leaves both of those working. Safe to run more than once.

-- 1. Old rules that let the public or signed-in users write to tables directly
DROP POLICY IF EXISTS "Allow public inserts" ON public.playgrounds_edits;
DROP POLICY IF EXISTS "Allow public inserts" ON public.playgrounds_new;
DROP POLICY IF EXISTS "Allow authenticated full access" ON public.playgrounds_main;
DROP POLICY IF EXISTS "Allow authenticated inserts" ON public.lga_boundaries;

-- 2. Stop the public listing every photo that is waiting for review (uploading still works)
DROP POLICY IF EXISTS "Allow public downloads on PhotosStaging" ON storage.objects;

-- 3. The search list is only read through the website's own API
REVOKE SELECT ON public.playgrounds_search_mv FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
  f record;
BEGIN
  FOR f IN
    SELECT p.oid::regprocedure AS name, p.proname, p.proconfig
    FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace AND p.prokind = 'f'
      AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')  -- not from extensions
  LOOP
    -- 4. Fix where each function looks for tables (the same places it looks now)
    IF NOT EXISTS (SELECT 1 FROM unnest(f.proconfig) c WHERE c LIKE 'search_path=%') THEN
      EXECUTE format('ALTER FUNCTION %s SET search_path = public, extensions, pg_temp', f.name);
    END IF;
    -- 5. Maintenance functions: only the secret key and the database itself may run them
    IF f.proname IN ('drop_all_playground_tables', 'calculate_playground_scores',
                     'calculate_score_and_classify', 'update_playground_boundaries') THEN
      EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', f.name);
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', f.name);
    END IF;
  END LOOP;
END $$;

-- Check: the code of drop_all_playground_tables, and what keeps the search list up to date
SELECT 'function' AS kind, p.proname::text AS name, p.prosrc AS details
FROM pg_proc p
WHERE p.pronamespace = 'public'::regnamespace
  AND (p.proname = 'drop_all_playground_tables' OR p.prosrc ILIKE '%playgrounds_search_mv%')
UNION ALL
SELECT 'trigger on playgrounds_main', t.tgname::text, pg_get_triggerdef(t.oid)
FROM pg_trigger t
WHERE t.tgrelid = 'public.playgrounds_main'::regclass AND NOT t.tgisinternal
UNION ALL
SELECT 'search list', 'playgrounds_search_mv', pg_get_viewdef('public.playgrounds_search_mv'::regclass)
UNION ALL
SELECT 'rule still allowing changes', tablename || ': ' || policyname, cmd || ' ' || roles::text
FROM pg_policies
WHERE cmd <> 'SELECT'
ORDER BY 1, 2;
