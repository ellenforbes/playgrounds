-- Lets people suggest removing a playground in "Edit Details", with a reason and the usual review email.
-- When a removal is approved, a full copy is saved in playgrounds_removed before the playground is deleted.
-- Run this before redeploying the two Edge Functions. Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.playgrounds_removed (
  uid        text PRIMARY KEY,
  name       text,
  reason     text,
  details    jsonb NOT NULL,     -- everything the playground had in playgrounds_main
  removed_at timestamptz NOT NULL DEFAULT now()
);

-- Private: only the secret key can read or change it.
ALTER TABLE public.playgrounds_removed ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.playgrounds_removed FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.playgrounds_removed TO service_role;

-- The reason given. Empty for ordinary edits.
ALTER TABLE public.playgrounds_edits ADD COLUMN IF NOT EXISTS remove_reason text;
ALTER TABLE public.playgrounds_edits_processed ADD COLUMN IF NOT EXISTS remove_reason text;

-- Check: the new column on both tables (should be 2)
SELECT count(*) AS new_columns FROM information_schema.columns
WHERE table_schema = 'public' AND table_name IN ('playgrounds_edits', 'playgrounds_edits_processed') AND column_name = 'remove_reason';
