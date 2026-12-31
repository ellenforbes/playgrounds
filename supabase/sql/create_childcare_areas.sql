-- The council and ABS SA2 area each childcare centre is in, for the statistics page.
-- Filled by event_scrapers/match_childcare_areas.py (part of the "Import ACECQA QLD Childcare Data" job in GitHub Actions).
-- Run this before the job. Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.childcare_areas (
  service_approval_number text PRIMARY KEY,  -- matches childcare_queensland.service_approval_number
  lga        text NOT NULL,                  -- "Brisbane", as on the statistics page
  sa2_code   bigint NOT NULL,                -- matches abs_population_sa2."SA2_CODE_2021"
  sa2_name   text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Anyone may read; only the secret key can write.
ALTER TABLE public.childcare_areas ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.childcare_areas;
CREATE POLICY "Public read access" ON public.childcare_areas FOR SELECT USING (true);
REVOKE ALL ON public.childcare_areas FROM anon, authenticated;
GRANT SELECT ON public.childcare_areas TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.childcare_areas TO service_role;
