-- Tables for Townsville and Cairns library events, filled by scrapers run on Ellen's computer.
-- Run this in the Supabase SQL Editor BEFORE get_brisbane_events_with_coords.sql and keep_event_history.sql,
-- which use them.
-- Anyone may read; only the service key (used by the scrapers) can write.

CREATE TABLE IF NOT EXISTS public.events_townsville (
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
ALTER TABLE public.events_townsville ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_townsville;
CREATE POLICY "Public read access" ON public.events_townsville FOR SELECT USING (true);

CREATE TABLE IF NOT EXISTS public.events_cairns (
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
ALTER TABLE public.events_cairns ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_cairns;
CREATE POLICY "Public read access" ON public.events_cairns FOR SELECT USING (true);
