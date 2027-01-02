-- Lets people suggest edits, moves and removals for libraries and pools, with the usual review email.
-- Run this before redeploying the two Edge Functions, and publish the website last. Safe to run more than once.

-- Suggestions waiting for review
CREATE TABLE IF NOT EXISTS public.place_edits (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind               text NOT NULL CHECK (kind IN ('library', 'pool')),
  place_id           uuid NOT NULL,    -- matches libraries.id or pools.id
  name               text,             -- the name when it was suggested
  changes            jsonb,            -- only what would change, by column name; empty for a removal
  remove_reason      text,             -- why it should be removed; empty for an edit
  status             text NOT NULL DEFAULT 'pending',
  submitted_at       timestamptz NOT NULL DEFAULT now(),
  submitted_by_email text,
  submitted_from_ip  text
);

-- Suggestions that have been approved or rejected
CREATE TABLE IF NOT EXISTS public.place_edits_processed (
  LIKE public.place_edits INCLUDING DEFAULTS INCLUDING CONSTRAINTS,
  processed_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (id)
);

-- A full copy of each library or pool that was removed
CREATE TABLE IF NOT EXISTS public.places_removed (
  place_id   uuid PRIMARY KEY,
  kind       text NOT NULL,
  name       text,
  reason     text,
  details    jsonb NOT NULL,           -- everything it had in libraries or pools
  removed_at timestamptz NOT NULL DEFAULT now()
);

-- Private: suggestions include the sender's email and IP address, so only the secret key can use these tables
DO $$
DECLARE
  t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['place_edits', 'place_edits_processed', 'places_removed'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('REVOKE ALL ON public.%I FROM anon, authenticated', t);
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON public.%I TO service_role', t);
  END LOOP;
END $$;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.libraries, public.pools TO service_role;

NOTIFY pgrst, 'reload schema';

-- Check: new_tables should be 3, and public_can_read should be 0
SELECT count(*) AS new_tables,
       count(*) FILTER (WHERE has_table_privilege('anon', c.oid, 'SELECT')) AS public_can_read
FROM pg_class c
WHERE c.relnamespace = 'public'::regnamespace AND c.relname IN ('place_edits', 'place_edits_processed', 'places_removed');
