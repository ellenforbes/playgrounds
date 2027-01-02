-- Each suburb and council outline is stored twice: in geom and in geom_transformed. This removes the
-- geom_transformed copy, which should free roughly 140 MB. The outlines in geom aren't changed.
--
-- Run this whole file first. Then run these two lines ONE AT A TIME, each in its own query, in this order.
-- The space is only freed once they finish:
--   VACUUM (FULL, ANALYZE) public.lga_boundaries;
--   VACUUM (FULL, ANALYZE) public.suburb_boundaries;

-- 1. The only function that reads geom_transformed now reads geom. Nothing else in it has changed.
CREATE OR REPLACE FUNCTION public.update_playground_boundaries()
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
DECLARE
  batch_size INT := 10;
  updated_count INT;
  total_updated INT := 0;
BEGIN
  -- Update LGA in batches
  LOOP
    WITH candidates AS (
      SELECT p.uid, l.lga_name
      FROM playgrounds_main p
      JOIN lga_boundaries l ON ST_Intersects(p.geom, l.geom)
      WHERE (p.lga IS NULL OR TRIM(p.lga) = '')
      LIMIT batch_size
    )
    UPDATE playgrounds_main p
    SET lga = c.lga_name
    FROM candidates c
    WHERE p.uid = c.uid;

    GET DIAGNOSTICS updated_count = ROW_COUNT;
    total_updated := total_updated + updated_count;
    EXIT WHEN updated_count = 0;

    RAISE NOTICE 'Updated % LGA records (total: %)', updated_count, total_updated;
  END LOOP;

  total_updated := 0;

  -- Update Suburb in batches
  LOOP
    WITH candidates AS (
      SELECT p.uid, s.sal_name
      FROM playgrounds_main p
      JOIN suburb_boundaries s ON ST_Intersects(p.geom, s.geom)
      WHERE (p.suburb IS NULL OR TRIM(p.suburb) = '')
      LIMIT batch_size
    )
    UPDATE playgrounds_main p
    SET suburb = c.sal_name
    FROM candidates c
    WHERE p.uid = c.uid;

    GET DIAGNOSTICS updated_count = ROW_COUNT;
    total_updated := total_updated + updated_count;
    EXIT WHEN updated_count = 0;

    RAISE NOTICE 'Updated % Suburb records (total: %)', updated_count, total_updated;
  END LOOP;

  RAISE NOTICE '✅ Playground boundaries updated';
END;
$function$;

-- 2. Remove each copy, but only if every outline in it is exactly the same as the one in geom.
--    If any differ, this stops with an error and removes nothing.
DO $$
DECLARE
  boundary_table text;
  different bigint;
BEGIN
  FOREACH boundary_table IN ARRAY ARRAY['lga_boundaries', 'suburb_boundaries'] LOOP
    IF EXISTS (SELECT 1 FROM information_schema.columns
               WHERE table_schema = 'public' AND table_name = boundary_table AND column_name = 'geom_transformed') THEN
      EXECUTE format(
        'SELECT count(*) FROM public.%I WHERE geom_transformed IS NOT NULL
           AND ST_AsEWKB(geom_transformed) IS DISTINCT FROM ST_AsEWKB(geom)', boundary_table) INTO different;
      IF different > 0 THEN
        RAISE EXCEPTION 'Nothing removed: % outlines in % differ between the two copies', different, boundary_table;
      END IF;
      EXECUTE format('ALTER TABLE public.%I DROP COLUMN geom_transformed', boundary_table);
    END IF;
  END LOOP;
END $$;

-- Check: copies_left should be 0, councils 548 and suburbs 7911
SELECT (SELECT count(*) FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name IN ('lga_boundaries', 'suburb_boundaries')
          AND column_name = 'geom_transformed') AS copies_left,
       (SELECT count(*) FROM public.lga_boundaries) AS councils,
       (SELECT count(*) FROM public.suburb_boundaries) AS suburbs;
