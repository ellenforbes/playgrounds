-- Lets an Unverified playground keep an estimated rating (Tiny, Small, Medium or Large) in "classification".
-- The map shows these in the rating's colour with a dark outline.
--   * Changing a playground to Digital or Field Visit replaces the estimate with the calculated rating.
--   * "Exists: Not Digitally Classifiable" and "Unsure If Exists" are replaced too (Jan 2027). They used to stick,
--     so a verified playground kept the wrong colour. "Super" and "Under Construction" are still kept.
--   * Changing it back to Unverified clears the rating, unless a new estimate is set at the same time.
-- Scoring and the rating cut-offs are the same as before. Safe to run more than once.

CREATE OR REPLACE FUNCTION public.trigger_calculate_score_and_classify()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare
  keep_estimate boolean := false;
begin
  -- Step 0: If Verified is NULL, set it to 'Field Visit'
  if NEW.verified is null then
    NEW.verified := 'Field Visit';
  end if;

  -- Step 1: If Verified is NOT 'Digital' or 'Field Visit', copy it to Classification,
  -- except that an Unverified playground can keep an estimated rating
  if NEW.verified not in ('Digital', 'Field Visit') then
    keep_estimate := NEW.verified = 'Unverified'
      and coalesce(NEW.classification in ('Tiny', 'Small', 'Medium', 'Large'), false);
    if keep_estimate and TG_OP = 'UPDATE' then
      -- A rating left over from when it was verified isn't an estimate
      keep_estimate := OLD.verified = 'Unverified' or NEW.classification is distinct from OLD.classification;
    end if;
    if not coalesce(keep_estimate, false) then
      NEW.classification := NEW.verified;
    end if;
  end if;

  -- Step 2: Calculate score
  NEW.score := (
    coalesce(NEW.spinning_pole,0)*0.5 +
    coalesce(NEW.spinning_bucket,0)*0.5 +
    coalesce(NEW.spring_rocker,0)*0.5 +
    coalesce(NEW.stairs,0)*1 +
    coalesce(NEW.metal_ladder,0)*1 +
    coalesce(NEW.rope_ladder,0)*1 +
    coalesce(NEW.monkey_bars,0)*1 +
    coalesce(NEW.rock_climbing,0)*1 +
    coalesce(NEW.other_climbing,0)*1 +
    coalesce(NEW.belt_swing,0)*1 +
    coalesce(NEW.baby_swing,0)*1 +
    coalesce(NEW.basket_swing,0)*1 +
    coalesce(NEW.hammock,0)*1 +
    coalesce(NEW.straight_slide,0)*1 +
    coalesce(NEW.spiral_slide,0)*1 +
    coalesce(NEW.merry_go_round,0)*1 +
    coalesce(NEW.balance_beam,0)*1 +
    coalesce(NEW.stepping_stones,0)*1 +
    coalesce(NEW.seesaw,0)*1 +
    coalesce(NEW.bridge,0)*1 +
    coalesce(NEW.tunnel,0)*1 +
    coalesce(NEW.firemans_pole,0)*1 +
    coalesce(NEW.tube_slide,0)*1.5 +
    coalesce(NEW.trampoline,0)*1.5 +
    coalesce(NEW.hamster_wheel,0)*1.5 +
    coalesce(NEW.double_slide,0)*2 +
    coalesce(NEW.dual_swing,0)*2 +
    coalesce(NEW.triple_slide,0)*3 +
    coalesce(NEW.rope_gym,0)*3 +
    (case when NEW.musical_play then 1 else 0 end) +
    (case when NEW.sensory_play then 1 else 0 end) +
    (case when NEW.activity_wall then 1 else 0 end) +
    (case when NEW.accessible then 1 else 0 end) +
    (case when NEW.pump_track then 1 else 0 end) +
    (case when NEW.scooter_track then 1 else 0 end) +
    (case when NEW.basketball then 1 else 0 end) +
    (case when NEW.tennis_court then 1 else 0 end) +
    (case when NEW.cricket_net then 1 else 0 end) +
    (case when NEW.skate_park then 1 else 0 end) +
    (case when NEW.sandpit then 1 else 0 end) +
    (case when NEW.talking_tube then 1 else 0 end) +
    (case when NEW.water_play then 1 else 0 end) +
    least(
      5,
      (
        select count(*)
        from regexp_split_to_table(coalesce(NEW.keywords,''), '\s*,\s*') kw
        where kw <> ''
      )
    ) +
    (case
      when lower(coalesce(NEW.flying_fox,'')) = 'large' then 2
      when lower(coalesce(NEW.flying_fox,'')) = 'small' then 1
      else 0
    end)
  );

  -- Step 3: Set classification based on score for Digital/Field Visit verifications
  if NEW.verified in ('Digital', 'Field Visit') then
    NEW.classification := case
      when NEW.classification = 'Super' then NEW.classification
      when NEW.classification = 'Under Construction' then NEW.classification
      when NEW.score < 5 then 'Tiny'
      when NEW.score >= 5 and NEW.score <= 12.5 then 'Small'
      when NEW.score > 12.5 and NEW.score <= 18.5 then 'Medium'
      when NEW.score > 18.5 then 'Large'
      else NEW.classification
    end;
  end if;

  return NEW;
end;
$function$;

-- Re-rate verified playgrounds that were stuck with one of those labels. Saving the row again runs the rule above.
UPDATE public.playgrounds_main
SET verified = verified, classification = classification
WHERE verified IN ('Digital', 'Field Visit')
  AND classification IN ('Exists: Not Digitally Classifiable', 'Unsure If Exists');

-- Two older functions that re-rate every playground at once. One would wipe the estimates and the other
-- uses out-of-date cut-offs. Each is deleted only if no other function or scheduled job mentions it.
DO $$
DECLARE
  old_name text;
BEGIN
  FOREACH old_name IN ARRAY ARRAY['calculate_playground_scores', 'calculate_score_and_classify'] LOOP
    IF EXISTS (SELECT 1 FROM pg_proc WHERE pronamespace = 'public'::regnamespace
               AND proname <> old_name AND prosrc ~ ('\m' || old_name || '\M'))
       OR EXISTS (SELECT 1 FROM cron.job WHERE command ~ ('\m' || old_name || '\M')) THEN
      RAISE WARNING 'Kept %, because something still uses it', old_name;
    ELSE
      EXECUTE format('DROP FUNCTION IF EXISTS public.%I()', old_name);
    END IF;
  END LOOP;
END $$;

-- Check: estimates_allowed should be true, old_functions_left and stuck_ratings should be 0
SELECT pg_get_functiondef('public.trigger_calculate_score_and_classify()'::regprocedure) LIKE '%keep_estimate%' AS estimates_allowed,
       (SELECT count(*) FROM pg_proc WHERE pronamespace = 'public'::regnamespace
        AND proname IN ('calculate_playground_scores', 'calculate_score_and_classify')) AS old_functions_left,
       (SELECT count(*) FROM public.playgrounds_main
        WHERE verified IN ('Digital', 'Field Visit')
          AND classification IN ('Exists: Not Digitally Classifiable', 'Unsure If Exists')) AS stuck_ratings;
