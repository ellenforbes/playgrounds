-- Playground submissions include the sender's IP address and email, so keep them private.
-- Only the Edge Functions (which use the secret key) need these tables; the website doesn't
-- read or write them directly. Safe to run more than once.

DO $$
DECLARE
  t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'playgrounds_edits', 'playgrounds_new', 'playgrounds_edits_processed', 'playgrounds_new_processed'
  ] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('REVOKE ALL ON TABLE public.%I FROM anon, authenticated', t);
  END LOOP;
END $$;

-- Check: lists every table the public key could still change.
SELECT c.relname AS table_name,
       c.relrowsecurity AS row_security_on,
       (SELECT string_agg(p.policyname || ' (' || p.cmd || ')', ', ')
          FROM pg_policies p
         WHERE p.schemaname = 'public' AND p.tablename = c.relname AND p.cmd <> 'SELECT') AS write_policies
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p')
  AND (has_table_privilege('anon', c.oid, 'INSERT') OR has_table_privilege('anon', c.oid, 'UPDATE')
       OR has_table_privilege('anon', c.oid, 'DELETE'))
  AND (NOT c.relrowsecurity OR EXISTS (
        SELECT 1 FROM pg_policies p
         WHERE p.schemaname = 'public' AND p.tablename = c.relname AND p.cmd <> 'SELECT'))
ORDER BY 1;
