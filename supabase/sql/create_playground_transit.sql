-- Public transport rating for each playground, filled in by event_scrapers/rate_playground_transit.py.
-- Kept apart from playgrounds_main, so updating it never touches your playground details.
-- Anyone can read it, but only the secret key can change it. Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.playground_transit (
  uid             text PRIMARY KEY,   -- matches playgrounds_main.uid
  rating          text NOT NULL CHECK (rating IN ('Fantastic', 'Great', 'Good', 'Okay', 'Poor', 'Terrible')),
  mode            text,               -- Bus, Train, Tram or Ferry: the service behind the rating (empty for Poor and Terrible)
  route           text,               -- its route number (empty for trains, which are counted together at a station)
  every_minutes   integer,            -- 15, 30 or 60: it runs at least this often on weekdays, 7am to 7pm
  stop            text,               -- the stop used
  stop_distance_m integer,            -- straight-line distance to that stop
  nearest_stop_m  integer,            -- nearest stop of any kind, if there is one within 800 m
  updated_at      timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.playground_transit ADD COLUMN IF NOT EXISTS mode text;  -- in case the first version was already run

ALTER TABLE public.playground_transit ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public read access" ON public.playground_transit;
CREATE POLICY "Public read access" ON public.playground_transit FOR SELECT TO anon, authenticated USING (true);

REVOKE ALL ON public.playground_transit FROM anon, authenticated;
GRANT SELECT ON public.playground_transit TO anon, authenticated;
GRANT ALL ON public.playground_transit TO service_role;

-- Check: how many playgrounds have each rating (empty until the job has run)
SELECT rating, count(*) FROM public.playground_transit GROUP BY rating ORDER BY count(*) DESC;
