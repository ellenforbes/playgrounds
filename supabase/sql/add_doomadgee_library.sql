-- Adds Doomadgee's library, which opened in March 2026. It wasn't in the State Library file used for add_qld_libraries.sql.
-- Details and position: State Library of Queensland's online directory, checked 2 January 2027.
-- It shows on the map as soon as this is run. Safe to run more than once.

INSERT INTO public.libraries (id, name, website, address, open, latitude, longitude, council, type, source)
SELECT 'cab44021-2cc1-5491-b6b5-8418a5287484'::uuid,
  'Gudidja Marralda Gwarrdon (Doomadgee IKC)',
  'https://plconnect.slq.qld.gov.au/directory/doomadgee-shire-council/gudidja-marralda-gwarrdon-doomadgee-ikc',
  '11 Knott Street, Doomadgee 4830 (opposite the power station)',
  'Mon: 10:00am-6:00pm
Tue: 10:00am-6:00pm
Wed: 10:00am-6:00pm
Thu: 10:00am-6:00pm
Fri: 10:00am-6:00pm
Sat: Closed
Sun: Closed',
  -17.940794, 138.826094, 'Doomadgee', 'Indigenous Knowledge Centre', 'State Library of Queensland'
WHERE NOT EXISTS (SELECT 1 FROM public.libraries WHERE id::text = 'cab44021-2cc1-5491-b6b5-8418a5287484');

-- Check: this should show one row
SELECT name, address, council FROM public.libraries WHERE council = 'Doomadgee';
