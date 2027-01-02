-- Sets each pool's council from the lga_boundaries outline its pin is in, now and whenever a pool is added or moved.
-- A council typed in by hand is replaced. A pool outside every outline (such as just off the coast) keeps its council.
-- Safe to run more than once.

CREATE OR REPLACE FUNCTION public.set_pool_council()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
DECLARE
  found_council text;
BEGIN
  -- The boundaries call two councils 'Flinders (Qld)' and 'Central Highlands (Qld)'; the map leaves off the ending
  SELECT regexp_replace(l.lga_name, '\s*\(Qld\)$', '') INTO found_council
  FROM lga_boundaries l
  WHERE ST_Intersects(l.geom, ST_SetSRID(ST_MakePoint(NEW.longitude, NEW.latitude), 4326))
  ORDER BY l.id
  LIMIT 1;

  NEW.council := coalesce(found_council, NEW.council);
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_pool_council() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_pool_council() TO service_role;

DROP TRIGGER IF EXISTS set_pool_council ON public.pools;
CREATE TRIGGER set_pool_council
  BEFORE INSERT OR UPDATE OF latitude, longitude, council ON public.pools
  FOR EACH ROW EXECUTE FUNCTION public.set_pool_council();

-- Check the pools already there. Saving a row again runs the rule above.
UPDATE public.pools SET council = council;

-- Check: how many pools each council has. rule_on should be 1.
SELECT council, count(*) AS pools,
       (SELECT count(*) FROM pg_trigger WHERE tgrelid = 'public.pools'::regclass AND tgname = 'set_pool_council') AS rule_on
FROM public.pools GROUP BY council ORDER BY council;
