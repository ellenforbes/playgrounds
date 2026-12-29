-- Table for event_scrapers/scrape_moretonbay_events.py.
-- Run this in the Supabase SQL Editor BEFORE get_brisbane_events_with_coords.sql,
-- which reads from it.

CREATE TABLE IF NOT EXISTS public.events_moretonbay (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  datetime timestamptz NOT NULL,
  location text,
  url text,
  latitude numeric,
  longitude numeric,
  display_category text NOT NULL DEFAULT 'council'
);

-- Anyone may read; only the service key (used by the scrapers) can write.
ALTER TABLE public.events_moretonbay ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_moretonbay;
CREATE POLICY "Public read access" ON public.events_moretonbay FOR SELECT USING (true);
