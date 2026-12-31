-- Two changes to the public transport ratings:
--   Fantastic is new: a service at least every 15 minutes, within 200 m.
--   Good is now only every 30 minutes within 400 m. Every 15 minutes within 800 m becomes Okay.
-- Run it once, before the next monthly rating job (3 January), or that job can't save its ratings.
-- Safe to run more than once.

ALTER TABLE public.playground_transit DROP CONSTRAINT IF EXISTS playground_transit_rating_check;
ALTER TABLE public.playground_transit ADD CONSTRAINT playground_transit_rating_check
  CHECK (rating IN ('Fantastic', 'Great', 'Good', 'Okay', 'Poor', 'Terrible'));

-- Update the ratings already saved, so there's no need to wait for the job
UPDATE public.playground_transit SET rating = 'Fantastic'
WHERE rating = 'Great' AND every_minutes = 15 AND stop_distance_m <= 200;

-- A 15-minute service within 400 m is Great, so these are the ones further away
UPDATE public.playground_transit SET rating = 'Okay'
WHERE rating = 'Good' AND every_minutes = 15;

-- Check: how many playgrounds have each rating
SELECT rating, count(*) FROM public.playground_transit GROUP BY rating ORDER BY count(*) DESC;
