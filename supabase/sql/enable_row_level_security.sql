-- Turns on Row-Level Security for every table that doesn't have it yet. Tables the public can read
-- now get a rule that keeps them readable; nothing becomes readable that wasn't before.
-- The scrapers, Vercel and Edge Functions use the secret key, which these rules don't apply to.
-- Safe to run more than once.

DO $$
DECLARE
  t record;
BEGIN
  FOR t IN
    SELECT c.oid, c.oid::regclass AS name
    FROM pg_class c
    WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r', 'p') AND NOT c.relrowsecurity
  LOOP
    BEGIN
      IF has_table_privilege('anon', t.oid, 'SELECT') THEN
        EXECUTE format('DROP POLICY IF EXISTS "Public can read" ON %s', t.name);
        EXECUTE format('CREATE POLICY "Public can read" ON %s FOR SELECT TO anon, authenticated USING (true)', t.name);
      END IF;
      EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY', t.name);
    EXCEPTION WHEN insufficient_privilege THEN
      RAISE NOTICE 'Skipped %, which belongs to Supabase', t.name;  -- e.g. spatial_ref_sys (PostGIS)
    END;
  END LOOP;
END $$;

-- Check: row_security_on should be true for everything except spatial_ref_sys
SELECT c.relname AS table_name, c.relrowsecurity AS row_security_on,
       has_table_privilege('anon', c.oid, 'SELECT')
         AND (NOT c.relrowsecurity OR EXISTS (
           SELECT 1 FROM pg_policies p
           WHERE p.schemaname = 'public' AND p.tablename = c.relname AND p.cmd IN ('SELECT', 'ALL')
             AND p.roles && ARRAY['public', 'anon']::name[])) AS public_can_read
FROM pg_class c
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r', 'p')
ORDER BY c.relrowsecurity, c.relname;
