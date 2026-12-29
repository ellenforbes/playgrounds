-- Stops the public key from adding, changing or deleting anything in the database. Reading is
-- unchanged. The scrapers, Vercel and Edge Functions use the secret key, so they can still write.
-- Safe to run more than once.

DO $$
DECLARE
  t record;
BEGIN
  -- Tables, and views too because some views can be written through
  FOR t IN
    SELECT c.oid::regclass AS name
    FROM pg_class c
    WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r', 'p', 'v', 'm', 'f')
  LOOP
    BEGIN
      EXECUTE format('REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON %s FROM PUBLIC, anon, authenticated', t.name);
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE NOTICE 'Skipped %, which belongs to Supabase', t.name;  -- e.g. spatial_ref_sys (PostGIS)
    END;
  END LOOP;
END $$;

-- The same for tables created from now on
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON TABLES FROM anon, authenticated;

-- Check: anything left that the public key might be able to change
SELECT 'table or view' AS kind, c.relname::text AS name, NULL AS details
FROM pg_class c
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r', 'p', 'v', 'm', 'f')
  AND has_table_privilege('anon', c.oid, 'INSERT, UPDATE, DELETE, TRUNCATE')
UNION ALL
SELECT 'function with full access', p.oid::regprocedure::text, NULL
FROM pg_proc p
WHERE p.pronamespace = 'public'::regnamespace AND p.prosecdef
  AND has_function_privilege('anon', p.oid, 'EXECUTE')
  AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')  -- not from extensions
UNION ALL
SELECT 'photo storage rule', policyname::text, concat_ws(' | ', cmd, roles::text, qual, with_check)
FROM pg_policies
WHERE schemaname = 'storage' AND cmd <> 'SELECT'
ORDER BY 1, 2;
