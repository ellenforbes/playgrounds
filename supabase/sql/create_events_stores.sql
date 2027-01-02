-- Table for event_scrapers/scrape_store_events.py (kids' events at Bunnings, IKEA and Apple stores).
-- Run this in the Supabase SQL Editor BEFORE get_brisbane_events_with_coords.sql and keep_event_history.sql,
-- which use it.
-- Anyone may read; only the service key (used by the scraper) can write.

CREATE TABLE IF NOT EXISTS public.events_stores (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  retailer text NOT NULL,         -- Bunnings, IKEA or Apple: each is replaced separately
  title text NOT NULL,
  description text,
  datetime timestamptz NOT NULL,
  start_timezone text NOT NULL DEFAULT 'Australia/Brisbane',  -- NSW stores have daylight saving
  location text,
  url text,
  latitude numeric,
  longitude numeric,
  cost text,
  bookingsrequired text,
  display_category text NOT NULL DEFAULT 'store'
);
ALTER TABLE public.events_stores ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public read access" ON public.events_stores;
CREATE POLICY "Public read access" ON public.events_stores FOR SELECT USING (true);
