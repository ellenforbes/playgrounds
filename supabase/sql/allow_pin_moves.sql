-- Lets people move a playground's pin in "Edit Details", with the usual review email.
-- Redeploy the two Edge Functions BEFORE running this: the old review function can't approve edits once
-- these columns exist. Publish the website last. Safe to run more than once.

-- The suggested location. Empty when an edit doesn't move the pin.
ALTER TABLE public.playgrounds_edits
  ADD COLUMN IF NOT EXISTS lat double precision, ADD COLUMN IF NOT EXISTS lng double precision;
ALTER TABLE public.playgrounds_edits_processed
  ADD COLUMN IF NOT EXISTS lat double precision, ADD COLUMN IF NOT EXISTS lng double precision;

-- Tell the site's data service about the new columns
NOTIFY pgrst, 'reload schema';

-- Check: the two new columns on both tables (should be 4)
SELECT count(*) AS new_columns FROM information_schema.columns
WHERE table_schema = 'public' AND table_name IN ('playgrounds_edits', 'playgrounds_edits_processed')
  AND column_name IN ('lat', 'lng');
