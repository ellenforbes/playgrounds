-- Keeps past events in events_history, so they can be reviewed later.
-- The importers empty and refill their tables on every run. When an event dated today or earlier is
-- deleted, or its date is overwritten, a copy is saved here first. The importers don't need to change.
-- The map never reads this table, and only you (and the secret key) can see it.
-- Safe to run more than once.

CREATE TABLE IF NOT EXISTS public.events_history (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source text NOT NULL,             -- the table it came from, e.g. events_logan
  title text,
  starts_local timestamp NOT NULL,  -- date and time where the event was held
  starts_at timestamptz NOT NULL,   -- the same moment as an exact time, for sorting across states
  location text,
  latitude numeric,
  longitude numeric,
  category text,
  url text,
  description text,
  details jsonb,                    -- every other column the source table had
  saved_at timestamptz NOT NULL DEFAULT now(),
  event_key text NOT NULL UNIQUE    -- stops the same event being saved twice
);
CREATE INDEX IF NOT EXISTS events_history_starts_at_idx ON public.events_history (starts_at);

ALTER TABLE public.events_history ENABLE ROW LEVEL SECURITY;  -- no policies, so the public can't read it
REVOKE ALL ON public.events_history FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.events_history TO service_role;

-- Settings from each trigger: the start column, the time zone, and 'local' if the table stores local
-- time labelled as UTC.
CREATE OR REPLACE FUNCTION public.save_event_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $function$
DECLARE
  event jsonb := to_jsonb(OLD);
  zone text := COALESCE(event->>'start_timezone', TG_ARGV[1]);
  stored timestamptz := (event->>TG_ARGV[0])::timestamptz;
  local_start timestamp;
  event_title text := COALESCE(event->>'title', event->>'name', event->>'subject');
  event_location text := COALESCE(event->>'location', concat_ws(', ', event->>'venue_name', event->>'venue_address'));
BEGIN
  IF stored IS NULL THEN RETURN NULL; END IF;
  IF TG_OP = 'UPDATE' AND stored IS NOT DISTINCT FROM (to_jsonb(NEW)->>TG_ARGV[0])::timestamptz THEN RETURN NULL; END IF;

  local_start := stored AT TIME ZONE CASE WHEN TG_ARGV[2] = 'local' THEN 'UTC' ELSE zone END;
  IF local_start::date > (now() AT TIME ZONE zone)::date THEN RETURN NULL; END IF;  -- hasn't happened yet

  INSERT INTO public.events_history
    (source, title, starts_local, starts_at, location, latitude, longitude, category, url, description, details, event_key)
  VALUES (
    TG_TABLE_NAME, event_title, local_start, local_start AT TIME ZONE zone, event_location,
    (event->>'latitude')::numeric, (event->>'longitude')::numeric, event->>'display_category',
    COALESCE(event->>'url', event->>'web_link'), event->>'description',
    jsonb_strip_nulls(event - ARRAY['id', 'title', 'name', 'subject', 'location', 'latitude', 'longitude',
      'display_category', 'url', 'web_link', 'description', TG_ARGV[0]]),
    md5(concat_ws('|', TG_TABLE_NAME, event_title, local_start::text, event_location))
  )
  ON CONFLICT (event_key) DO UPDATE SET
    latitude = EXCLUDED.latitude, longitude = EXCLUDED.longitude, category = EXCLUDED.category,
    url = EXCLUDED.url, description = EXCLUDED.description, details = EXCLUDED.details;
  RETURN NULL;
END;
$function$;
REVOKE ALL ON FUNCTION public.save_event_history() FROM PUBLIC, anon, authenticated;

-- Turn it on for every events and playgroups table. A new importer's table needs a line here too.
DO $$
DECLARE t record;
BEGIN
  FOR t IN SELECT * FROM (VALUES
    ('brisbane_events',      'start_datetime', 'Australia/Brisbane', 'utc'),
    ('events_goldcoast',     'datetime',       'Australia/Brisbane', 'utc'),
    ('events_logan',         'datetime',       'Australia/Brisbane', 'utc'),
    ('events_scenicrim',     'datetime',       'Australia/Brisbane', 'utc'),
    ('events_redland',       'datetime',       'Australia/Brisbane', 'utc'),
    ('events_moretonbay',    'datetime',       'Australia/Brisbane', 'utc'),
    ('events_noosa',         'datetime',       'Australia/Brisbane', 'utc'),
    ('events_gympie',        'datetime',       'Australia/Brisbane', 'utc'),
    ('events_gladstone',     'datetime',       'Australia/Brisbane', 'utc'),
    ('events_mackay',        'datetime',       'Australia/Brisbane', 'utc'),
    ('events_townsville',    'datetime',       'Australia/Brisbane', 'utc'),
    ('events_cairns',        'datetime',       'Australia/Brisbane', 'utc'),
    ('events_sunshinecoast', 'datetime',       'Australia/Brisbane', 'utc'),
    ('events_ipswich',       'datetime',       'Australia/Brisbane', 'utc'),
    ('events_stores',        'datetime',       'Australia/Brisbane', 'utc'),  -- NSW stores: start_timezone
    ('events_facebook',      'date_timestamp', 'Australia/Brisbane', 'utc'),
    ('playgroups_qld',       'datetime_stamp', 'Australia/Brisbane', 'utc'),
    ('events_tweed',         'datetime',       'Australia/Sydney',   'utc'),
    ('events_cessnock',      'start_date',     'Australia/Sydney',   'local'),  -- Eventbrite, all regions
    ('events_newcastle',     'start_datetime', 'Australia/Sydney',   'local'),
    ('events_midcoast',      'start_datetime', 'Australia/Sydney',   'local'),
    ('events_lakemac',       'start_date',     'Australia/Sydney',   'local'),
    ('events_muswellbrook',  'datetime',       'Australia/Sydney',   'local'),
    ('events_upperhunter',   'datetime',       'Australia/Sydney',   'local'),
    ('events_singleton',     'datetime',       'Australia/Sydney',   'local'),
    ('events_portstephens',  'datetime',       'Australia/Sydney',   'local'),
    ('events_dungog',        'datetime',       'Australia/Sydney',   'local'),
    ('events_maitland',      'datetime',       'Australia/Sydney',   'local'),
    ('playgroups_nsw',       'datetime',       'Australia/Sydney',   'local')
  ) AS v(name, start_column, zone, stored_as)
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS save_event_history ON public.%I', t.name);
    EXECUTE format('CREATE TRIGGER save_event_history AFTER DELETE OR UPDATE ON public.%I
                    FOR EACH ROW EXECUTE FUNCTION public.save_event_history(%L, %L, %L)',
                   t.name, t.start_column, t.zone, t.stored_as);
  END LOOP;
END $$;

-- Check: this should say 29
SELECT count(*) AS tables_keeping_history FROM pg_trigger WHERE tgname = 'save_event_history';
