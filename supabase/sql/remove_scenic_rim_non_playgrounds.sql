-- Remove four Scenic Rim entries from the December 2026 import that don't look like public playgrounds
-- (no playground visible in the 2019 aerial photo). This can't be undone from Supabase, but the
-- details are still in playgrounds_to_add_with_council_details.csv.
-- Should return four rows. Safe to run more than once (the second time returns none).

delete from public.playground_transit
where uid in (
  '3763a1f3-cb70-5b87-97c4-5fe79b2ce925', '4bcd6220-1920-5c13-ba42-10fff556d0a0',
  'afc1b838-2323-5353-9f56-84695f8285f2', '31f2b36b-9783-58b4-a77c-a7d4454e43f5'
);

delete from public.playgrounds_main
where verified = 'Unverified' and lga = 'Scenic Rim' and (uid, name) in (
  ('3763a1f3-cb70-5b87-97c4-5fe79b2ce925', 'The Playground'),          -- Bromelton
  ('4bcd6220-1920-5c13-ba42-10fff556d0a0', 'Endeavour Replica Maze'),  -- Tamrookum Creek
  ('afc1b838-2323-5353-9f56-84695f8285f2', 'Kids Play Ground'),        -- Tamrookum Creek
  ('31f2b36b-9783-58b4-a77c-a7d4454e43f5', 'Skills Area')              -- Wyaralong
)
returning name, suburb;
