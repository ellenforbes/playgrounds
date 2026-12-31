-- Riverdale Park, Meadowbrook: add the equipment found in photos and Logan council's list.
-- It stays Unverified, with an estimated rating of Medium (score 18). The score is worked out automatically.
-- Only runs while the playground is still Unverified, so it can't overwrite a later check of yours.
begin;

update public.playgrounds_main
set tube_slide      = 2,
    belt_swing      = 2,   -- the fourth swing (moulded, supportive seat) is not counted
    baby_swing      = 1,
    stairs          = 1,
    bridge          = 1,   -- enclosed net walkway
    other_climbing  = 3,   -- net and two dinosaur structures
    stepping_stones = 1,   -- log steppers
    trampoline      = 1,
    spring_rocker   = 1,   -- mini dinosaur
    sandpit         = true,
    keywords        = 'Dinosaur, Eggs, Tee Pee',
    shade           = 'Sail',
    seating         = 'Table and Bench Covered',
    bbq             = true,
    bubbler         = true,
    classification  = 'Medium'
where uid = 'f6b38f00-2a26-4579-b1aa-b71174c5c290'
  and verified = 'Unverified';

commit;

-- Should show one row: Riverdale Park, Unverified, Medium, 18.
select name, suburb, verified, classification, score, keywords
from public.playgrounds_main
where uid = 'f6b38f00-2a26-4579-b1aa-b71174c5c290';
