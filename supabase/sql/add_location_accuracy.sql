-- Lets the childcare importer record how exact each saved location is, and which address it matched.
-- Run this before the next childcare import. Safe to run more than once; no locations change here.

ALTER TABLE public.geocode_cache
  ADD COLUMN IF NOT EXISTS accuracy text,          -- manual, exact, near, street, old or suburb
  ADD COLUMN IF NOT EXISTS matched_address text;

-- Tell the site's data service about the new columns
NOTIFY pgrst, 'reload schema';

-- Check: how many locations have an accuracy yet (0 until the importer runs)
SELECT count(*) AS saved_locations, count(accuracy) AS with_accuracy FROM public.geocode_cache;
