-- Move two misplaced pins to where the playground is in the aerial photo.
-- Only the location changes. boundaries_updated = false is what the review function sets when a pin moves.
begin;

update public.playgrounds_main   -- Corramulling Park, The Gap (was -27.450042, 152.938425)
set geom = 'SRID=4326;POINT(152.94128 -27.449821)', boundaries_updated = false
where uid = 'fc0b25cb-e5a1-4314-8fa3-99c57c4e6448';

update public.playgrounds_main   -- Pine Rivers Park, Strathpine (was -27.311882, 152.997155)
set geom = 'SRID=4326;POINT(152.9962 -27.31461)', boundaries_updated = false
where uid = '5e6b9231-0dff-4f81-a7bf-f8cc22d7bfed';

commit;

-- Should list both playgrounds, still Small and Large.
select name, suburb, classification, score
from public.playgrounds_main
where uid in ('fc0b25cb-e5a1-4314-8fa3-99c57c4e6448', '5e6b9231-0dff-4f81-a7bf-f8cc22d7bfed');
