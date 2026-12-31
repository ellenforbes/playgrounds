-- Lets people correct a playground's nearby cafe in "Edit Details", with the usual review email.
-- Approved corrections are saved in playground_cafe_edits. The map always uses them ahead of the cafes from
-- OpenStreetMap, and the monthly cafe job never touches this table, so a cafe marked as not there stays gone.
-- Run create_playground_cafes.sql first. Run this before redeploying the two Edge Functions. Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.playground_cafe_edits (
  uid        text PRIMARY KEY,                -- matches playgrounds_main.uid
  no_cafe    boolean NOT NULL DEFAULT false,  -- true = there's no cafe within 200 m, whatever OpenStreetMap says
  name       text,
  distance_m integer CHECK (distance_m BETWEEN 0 AND 200),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Anyone may read; only the secret key can write.
ALTER TABLE public.playground_cafe_edits ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.playground_cafe_edits;
CREATE POLICY "Public read access" ON public.playground_cafe_edits FOR SELECT TO anon, authenticated USING (true);
REVOKE ALL ON public.playground_cafe_edits FROM anon, authenticated;
GRANT SELECT ON public.playground_cafe_edits TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.playground_cafe_edits TO service_role;

-- The suggested cafe on each submission. All empty when an edit doesn't change the cafe.
ALTER TABLE public.playgrounds_edits
  ADD COLUMN IF NOT EXISTS no_cafe boolean, ADD COLUMN IF NOT EXISTS cafe_name text, ADD COLUMN IF NOT EXISTS cafe_distance_m integer;
ALTER TABLE public.playgrounds_edits_processed
  ADD COLUMN IF NOT EXISTS no_cafe boolean, ADD COLUMN IF NOT EXISTS cafe_name text, ADD COLUMN IF NOT EXISTS cafe_distance_m integer;

-- To go back to OpenStreetMap's cafe for a playground, delete its row from playground_cafe_edits.

-- Check: the three new columns on both tables (should be 6)
SELECT count(*) AS new_columns FROM information_schema.columns
WHERE table_schema = 'public' AND table_name IN ('playgrounds_edits', 'playgrounds_edits_processed')
  AND column_name IN ('no_cafe', 'cafe_name', 'cafe_distance_m');
