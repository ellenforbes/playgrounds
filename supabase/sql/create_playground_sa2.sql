-- The ABS SA2 area each playground is in, for the statistics page.
-- Filled by event_scrapers/match_playground_sa2.py (the "Update Statistics Areas" job in GitHub Actions).
-- Run this before the job. Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.playground_sa2 (
  uid        text PRIMARY KEY,   -- matches playgrounds_main.uid
  sa2_code   bigint NOT NULL,    -- matches abs_population_sa2."SA2_CODE_2021"
  sa2_name   text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Anyone may read; only the secret key can write.
ALTER TABLE public.playground_sa2 ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.playground_sa2;
CREATE POLICY "Public read access" ON public.playground_sa2 FOR SELECT USING (true);
REVOKE ALL ON public.playground_sa2 FROM anon, authenticated;
GRANT SELECT ON public.playground_sa2 TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.playground_sa2 TO service_role;
