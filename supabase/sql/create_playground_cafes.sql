-- The nearest cafe within 200 m of each playground, from OpenStreetMap. Playgrounds without one aren't listed.
-- Filled by event_scrapers/match_playground_cafes.py ("Find Cafes Near Playgrounds" in GitHub Actions).
-- Run this before the job. Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.playground_cafes (
  uid        text PRIMARY KEY,    -- matches playgrounds_main.uid
  name       text,                -- empty if OpenStreetMap has no name for it
  distance_m integer NOT NULL,    -- straight-line distance from the playground's pin
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Anyone may read; only the secret key can write.
ALTER TABLE public.playground_cafes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.playground_cafes;
CREATE POLICY "Public read access" ON public.playground_cafes FOR SELECT TO anon, authenticated USING (true);
REVOKE ALL ON public.playground_cafes FROM anon, authenticated;
GRANT SELECT ON public.playground_cafes TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.playground_cafes TO service_role;

-- Check: how many playgrounds have a cafe nearby (0 until the job has run)
SELECT count(*) AS playgrounds_with_a_cafe FROM public.playground_cafes;
