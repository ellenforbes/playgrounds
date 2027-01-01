-- The childcare centres on the Queensland Government's Free Kindy Finder, so the map can show which daycares
-- run a kindergarten program. Also holds the state school kindies that are on the finder but not in the national
-- register (ACECQA), which the map shows with a note. Filled by event_scrapers/match_free_kindy.py (part of the "Import ACECQA QLD
-- Childcare Data" job in GitHub Actions). Run this before the job. Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.childcare_free_kindy (
  centre_id   text PRIMARY KEY,  -- childcare_queensland.service_approval_number, or FK-<finder id> if not in the register
  finder_name text NOT NULL,     -- the centre's name on the Free Kindy Finder
  finder_type text NOT NULL,     -- Long Day Care, Sessional Kindergarten or State Delivered Kindergarten
  matched_by  text NOT NULL,     -- how it was matched: name, address and name, address, or not in register
  address     text,              -- this and the rest are only filled in for centres not in the register
  suburb      text,
  postcode    text,
  latitude    double precision,
  longitude   double precision,
  website     text,
  updated_at  timestamptz NOT NULL DEFAULT now()
);

-- Anyone may read; only the secret key can write.
ALTER TABLE public.childcare_free_kindy ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.childcare_free_kindy;
CREATE POLICY "Public read access" ON public.childcare_free_kindy FOR SELECT USING (true);
REVOKE ALL ON public.childcare_free_kindy FROM anon, authenticated;
GRANT SELECT ON public.childcare_free_kindy TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.childcare_free_kindy TO service_role;
NOTIFY pgrst, 'reload schema';
