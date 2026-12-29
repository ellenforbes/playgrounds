-- Table for event_scrapers/scrape_goldcoast_events.py.
-- Run this in the Supabase SQL Editor BEFORE get_brisbane_events_with_coords.sql,
-- which reads from it.

CREATE TABLE IF NOT EXISTS public.events_goldcoast (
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
ALTER TABLE public.events_goldcoast ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_goldcoast;
CREATE POLICY "Public read access" ON public.events_goldcoast FOR SELECT USING (true);
