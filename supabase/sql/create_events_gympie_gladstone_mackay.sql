-- Tables for event_scrapers/scrape_gympie_events.py, scrape_gladstone_events.py and scrape_mackay_events.py.
-- Run this in the Supabase SQL Editor BEFORE get_brisbane_events_with_coords.sql and keep_event_history.sql,
-- which use them.

CREATE TABLE IF NOT EXISTS public.events_gympie (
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
ALTER TABLE public.events_gympie ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_gympie;
CREATE POLICY "Public read access" ON public.events_gympie FOR SELECT USING (true);

CREATE TABLE IF NOT EXISTS public.events_gladstone (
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
ALTER TABLE public.events_gladstone ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_gladstone;
CREATE POLICY "Public read access" ON public.events_gladstone FOR SELECT USING (true);

CREATE TABLE IF NOT EXISTS public.events_mackay (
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
ALTER TABLE public.events_mackay ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_mackay;
CREATE POLICY "Public read access" ON public.events_mackay FOR SELECT USING (true);

-- Anyone may read; only the service key (used by the scrapers) can write.
