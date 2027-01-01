-- Adds the 215 Queensland public libraries that weren't on the map yet. Libraries already there are not changed.
-- Names, addresses and opening hours: State Library of Queensland, public libraries directory 2026 (CC BY 4.0).
-- They show on the map as soon as this is run. Safe to run more than once.

BEGIN;

ALTER TABLE public.libraries ADD COLUMN IF NOT EXISTS council text;
ALTER TABLE public.libraries ADD COLUMN IF NOT EXISTS type text;    -- e.g. Indigenous Knowledge Centre
ALTER TABLE public.libraries ADD COLUMN IF NOT EXISTS source text;  -- who to credit for the row

INSERT INTO public.libraries (id, name, website, address, open, latitude, longitude, council, type, source)
SELECT v.id::uuid, v.name, v.website, v.address, v.open, v.latitude, v.longitude, v.council, v.type, v.source
FROM (VALUES
  ('fd397c7f-dee0-5fdc-993f-7ea07b440328', 'Wik Mungkan Knowledge Centre (Aurukun IKC)', 'https://www.aurukun.qld.gov.au/services/cultural-services/', 'Wik Mungkan Indigenous Knowledge Centre, Aurukun 4892', 'Closed until further notice', -13.355047, 141.727925, 'Aurukun', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('a5ce8f88-78a1-5bb9-98d6-9694ec7f20e0', 'Bollon Library', 'https://www.balonne.qld.gov.au/Facilities-and-Recreation/Libraries-and-Education/Libraries', 'Main Street, Bollon 4488', 'Mon: Closed
Tue: Closed
Wed: Closed
Thu: Closed
Fri: 8:30am-12:30pm, 1:00pm-4:00pm
Sat: Closed
Sun: Closed', -28.032334, 147.481292, 'Balonne', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('af883f3b-fce2-50e2-992f-9dcd9b7b96f3', 'Dirranbandi Library', 'https://www.balonne.qld.gov.au/Facilities-and-Recreation/Libraries-and-Education/Libraries', 'Rural Transaction Centre, Dirranbandi 4486', 'Mon: 9:00am-12.30pm, 1:00pm-3.30pm
Tue: 9:00am-12.30pm, 1:00pm-3.30pm
Wed: 9:00am-12.30pm, 1:00pm-3.30pm
Thu: 9:00am-12.30pm, 1:00pm-3.30pm
Fri: 9:00am-12.30pm, 1:00pm-3.30pm
Sat: Closed
Sun: Closed', -28.586039, 148.226949, 'Balonne', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('0f07b2d0-2328-5608-8077-b9800c867711', 'Hebel Library', 'https://www.balonne.qld.gov.au/Facilities-and-Recreation/Libraries-and-Education/Libraries', 'William Street, Hebel 4486', 'Mon: Closed
Tue: Closed
Wed: 12:00 noon-6:00pm
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -28.972718, 147.795532, 'Balonne', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('bb60fa29-45ca-5b4c-bdf2-27a50ff280a9', 'St George Library', 'https://www.balonne.qld.gov.au/Facilities-and-Recreation/Libraries-and-Education/Libraries', '112-118 Victoria Street St, St George 4487', 'Mon: 8:30am-5:00pm
Tue: 8:30am-5:00pm
Wed: 8:30am-5:00pm
Thu: 8:30am-5:00pm
Fri: 8:30am-5:00pm
Sat: 9:00am-2:00pm
Sun: Closed', -28.03552, 148.58108, 'Balonne', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('4a277607-47f8-5eb7-a721-010e5fb0b240', 'Thallon Library', 'https://www.balonne.qld.gov.au/Facilities-and-Recreation/Libraries-and-Education/Libraries', 'William Street, Thallon 4497', 'Mon: Closed
Tue: Closed
Wed: 9:00am-12:00 noon, 1:00pm-4:00pm
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -28.634357, 148.86731, 'Balonne', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('a9d4e063-529f-5f3d-9254-e9d5f9776b81', 'Biloela Library', 'https://www.banana.qld.gov.au/Community-Tourism/Facilities/Libraries', 'Corner of Grevillea and Melton Streets, Biloela 4715', 'Mon: 9:00am-5.30pm
Tue: 9:00am-5.30pm
Wed: 9:00am-5.30pm
Thu: 9:00am-7:00pm
Fri: 9:00am-5.30pm
Sat: 9:15am-1:00pm
Sun: Closed', -24.399752, 150.512465, 'Banana', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('1b05f7ae-b7c0-5f74-9345-798cdff7aab5', 'Moura Library', 'https://www.banana.qld.gov.au/Community-Tourism/Facilities/Libraries', '34 Gillespie Street, Moura 4718', 'Mon: Closed
Tue: 8:30am-12:00 noon, 1:00pm-5:00pm
Wed: 8:30am-12:00 noon, 1:00pm-5:00pm
Thu: 8:30am-12:00 noon, 1:00pm-5:00pm
Fri: 8:30am-12:00 noon, 1:00pm-5:00pm
Sat: 9.30am-12:30pm
Sun: Closed', -24.571938, 149.974902, 'Banana', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('0ad3a1f4-2418-58fb-b1ba-1099b821e3ff', 'Taroom Library', 'https://www.banana.qld.gov.au/Community-Tourism/Facilities/Libraries', '24 Yaldwyn Street, Taroom 4420', 'Mon: Closed
Tue: 9.30am-1:00pm, 2:00pm-5:00pm
Wed: Closed
Thu: 9.30am-1:00pm, 2:00pm-5:00pm
Fri: 9.30am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -25.641398, 149.796047, 'Banana', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('65083204-d632-570e-a1ed-80e44dbc7fc4', 'Theodore Library', 'https://www.banana.qld.gov.au/Community-Tourism/Facilities/Libraries', 'Queensland Government Buildings, Theodore 4719', 'Mon: Closed
Tue: 10:00am - 12:00 noon, 1:00pm - 4:00pm
Wed: Closed
Thu: 10:00am - 12:00 noon, 1:00pm - 4:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -24.949371, 150.074934, 'Banana', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('cb65b28d-9ff4-5a80-9e37-f20d33fcebd3', 'Alpha Library', 'https://www.barcaldinerc.qld.gov.au/Living-here/Libraries', '29 Shakespeare St, Alpha 4724', 'Mon: 10:00am-12:45pm, 1:15pm-4:00pm
Tue: Closed
Wed: Closed
Thu: 10:00am-12:45pm, 1:15pm-4:00pm
Fri: 10:00am-12:45pm, 1:15pm-4:30pm
Sat: Closed
Sun: Closed', -23.648063, 146.642473, 'Barcaldine', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('de4bfec9-f962-5387-b1b8-b51304893c26', 'Aramac Library - Ollie Landers Community Library', 'https://www.barcaldinerc.qld.gov.au/Living-here/Libraries', '58 Gordon Street, Aramac 4726', 'Mon: 9:00am-1:00pm, 2:00pm-4:00pm
Tue: 9:00am-1:00pm, 2:00pm-4:00pm
Wed: 9:00am-1:00pm, 2:00pm-4:00pm
Thu: 9:00am-1:00pm, 2:00pm-4:00pm
Fri: 9:00am-1:00pm, 2:00pm-4:00pm
Sat: Closed
Sun: Closed', -22.971115, 145.241504, 'Barcaldine', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('e32234fa-7f4c-562e-af9c-d402cccac049', 'Barcaldine Library', 'https://www.barcaldinerc.qld.gov.au/Living-here/Libraries', '9 Beech Street, Barcaldine 4725', 'Mon: 9.30am-12.30pm, 1.30pm-4.30pm
Tue: 9.30am-12.30pm, 1.30pm-4.30pm
Wed: 9.30am-12.30pm, 1.30pm-4.30pm
Thu: 9.30am-12.30pm, 1.30pm-4.30pm
Fri: 9.30am-12.30pm, 1.30pm-4.30pm
Sat: Closed
Sun: Closed', -23.553803, 145.289168, 'Barcaldine', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('d27d2221-a1bd-5f7b-99e7-5f152c4568fa', 'Jericho Library', 'https://www.barcaldinerc.qld.gov.au/Living-here/Libraries', '8 Darwin Street, Jericho 4728', 'Mon: 9:00am-4:00pm
Tue: 9:00am-4:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-4:00pm
Fri: 9:00am-4:00pm
Sat: Closed
Sun: Closed', -23.601928, 146.125361, 'Barcaldine', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('2ec39892-3bfa-5b89-b95e-798b44dfec9d', 'Muttaburra Library', 'https://www.barcaldinerc.qld.gov.au/Living-here/Libraries', '20 Bruford Street, Muttaburra 4732', 'Mon: 9:00am-12:00 noon, 1:00pm-4:00pm
Tue: 9:00am-12:00 noon, 1:00pm-4:00pm
Wed: 9:00am-12:00 noon, 1:00pm-4:00pm
Thu: 9:00am-12:00 noon, 1:00pm-4:00pm
Fri: 9:00am-12:00 noon, 1:00pm-4:00pm
Sat: Closed
Sun: Closed', -22.592618, 144.546823, 'Barcaldine', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('2ac091bf-0ba3-5dd7-ba37-8f10f9a1f6ed', 'Jundah Public Library', 'https://www.barcoo.qld.gov.au/council-services/libraries/jundah-public-library', 'Jundah Visitor Information Centre, Jundah 4736', 'Mon: 8.00am-2:00pm
Tue: 11.30am-5:00pm
Wed: 8.00am-2:00pm
Thu: 8.00am-2:00pm
Fri: 8.00am-2:00pm
Sat: Closed
Sun: Closed', -24.831276, 143.058999, 'Barcoo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('d30af2af-ace2-57e1-b9c7-acea5682c48f', 'Stonehenge Library', 'https://www.barcoo.qld.gov.au/council-services/libraries/stonehenge-public-library', 'Stonehenge Visitor Information Centre, Stonehenge 4730', 'Mon: 8.00am-2:00pm
Tue: 8.00am-2:00pm
Wed: 8.00am-2:00pm / every second Wednesday11:30am-5:00pm 
Thu: 8.00am-2:00pm
Fri: 8.00am-2:00pm
Sat: Closed
Sun: Closed', -24.353773, 143.286331, 'Barcoo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('cbe69e88-4d22-5c77-b6d9-cb6acebb697c', 'Windorah Library', 'https://www.barcoo.qld.gov.au/Council-Services/Libraries/Windorah-Public-Library', 'Windorah Visitor Information Centre, Windorah 4481', 'Mon: March – October - 8:30am-5:00pm / November – February - 8:30am - 2:00pm
Tue: March – October - 8:30am-5:00pm / November – February - Closed
Wed: March – October - 8:30am-5:00pm / November – February - 8:30am - 2:00pm
Thu: March – October - 8:30am-5:00pm / November – February - Closed
Fri: March – October - 8:30am-5:00pm / November – February - 8:30am - 2:00pm
Sat: March to October - 8:00am-2:00pm / November – February - Closed
Sun: March to October - 8:00am-2:00pm / November – February - Closed', -25.420696, 142.655869, 'Barcoo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('cc2fdc50-7702-5432-9efd-014711e56626', 'Blackall library', 'https://www.btrc.qld.gov.au/Services/Libraries/Blackall-Library', '108 Shamrock Street, Blackall 4472', 'Mon: 8:30am-4:45pm
Tue: 8:30am-4:45pm
Wed: 8:30am-4:45pm
Thu: 8:30am-4:45pm
Fri: 8:30am-4:45pm
Sat: 9:00am-1:00pm
Sun: Closed', -24.424607, 145.464894, 'Blackall Tambo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('a9388aef-dfd7-5486-a84f-ac9c0a8abb5e', 'Tambo Library', 'https://www.btrc.qld.gov.au/Services/Libraries', '9 Arthur Street, Tambo 4478', 'Mon: 8:30am-4:45pm
Tue: 8:30am-4:45pm
Wed: 8:30am-4:45pm
Thu: 8:30am-4:45pm
Fri: 8:30am-4:45pm
Sat: 10am-1pm
Sun: Closed', -24.882206, 146.25634, 'Blackall Tambo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('53bb3d7d-8195-590d-9add-3b07ea70281b', 'Boulia Library', 'https://www.boulia.qld.gov.au/Services/Library-venue', '18 Herbert Street, Boulia 4829', 'Mon: 8:15am - 1:15pm, 2:15 - 5:00am
Tue: 8:15am - 1:15pm
Wed: 8:15am - 1:15pm
Thu: 8:15am - 1:15pm
Fri: 8:15am - 1:15pm
Sat: Closed
Sun: Closed', -22.911664, 139.912267, 'Boulia', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('3df172a9-f41a-5c58-803d-b814e6784402', 'Thargomindah Library', 'https://www.bulloo.qld.gov.au/Our-Community/Library', 'Thargomindah Visitor Information Centre, Thargomindah 4492', 'Mon: Closed
Tue: 10:00am-12:00pm, 2:00-4:00pm
Wed: 10:00am-12:00pm, 2:00-4:00pm
Thu: 10:00am-12:00pm, 2:00-4:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -27.99632, 143.824063, 'Bulloo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('0f08f82d-39e9-5cfa-8682-e0b5a1d39d1e', 'Bundaberg Library', 'https://www.bundaberg.qld.gov.au/Community/Community-directory/Bundaberg-Region-Community-Directory/Records/Bundaberg-Library', '49 Woondooma Street, BUNDABERG 4670', 'Mon: 9:30am-5:00pm
Tue: 9:30am-5:00pm
Wed: 9:30am-5:00pm
Thu: 9:30am-6:00pm
Fri: 9:30am-5:00pm
Sat: 9:00am-1:00pm
Sun: Closed', -24.868659, 152.348329, 'Bundaberg', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('aeb82279-e0c3-5dc8-8b59-5c18efcb2002', 'Childers Library', 'https://www.brcnow.bundaberg.qld.gov.au/2023/07/02/how-to-access-regions-four-local-libraries/', '49 Churchill Street, CHILDERS 4660', 'Mon: 9:00am-12:30pm, 1:30pm-5:00pm
Tue: 9:00am-12:30pm, 1:30pm-5:00pm
Wed: 9:00am-12:30pm, 1:30pm-5:00pm
Thu: 9:00am-12:30pm, 1:30pm-5:00pm
Fri: 9:00am-12:30pm, 1:30pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -25.235768, 152.27978, 'Bundaberg', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('b83c6823-893f-5fb0-8f5c-b858ee43e91d', 'Gin Gin Library', 'https://www.brcnow.bundaberg.qld.gov.au/2023/07/02/how-to-access-regions-four-local-libraries/', '4 Dear Street, GIN GIN 4671', 'Mon: 8:15am – 4:45pm
Tue: 8:15am – 4:45pm
Wed: 8:15am – 4:45pm
Thu: 8:15am – 4:45pm
Fri: 8:15am – 4:45pm
Sat: 9:00am-11:30pm
Sun: Closed', -24.989775, 151.953425, 'Bundaberg', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('7b4b29fb-e12d-55e7-b42c-42c393fd7cf3', 'Woodgate Library', 'https://www.brcnow.bundaberg.qld.gov.au/2023/07/02/how-to-access-regions-four-local-libraries/', 'Woodgate Beach Community Centre, WOODGATE BEACH 4660', 'Mon: Closed
Tue: Closed
Wed: 10:00am-2:00pm
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -25.115098, 152.571069, 'Bundaberg', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('477c4e73-9c02-5288-8349-3208a90ae3fb', 'Burdekin Library', 'https://www.burdekin.qld.gov.au/Library-arts-and-history/Libraries', '108 Graham Street, Ayr 4807', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-1:00pm
Sun: Closed', -19.576055, 147.404029, 'Burdekin', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ee5dffbd-19cb-5ec6-97b1-b472a20ba01f', 'Home Hill Library', 'https://www.burdekin.qld.gov.au/Library-arts-and-history/Libraries', '77-79 Ninth Avenue, Home Hill 4806', 'Mon: 1:00pm-5:00pm
Tue: 1:00pm-5:00pm
Wed: 10:00am-12:00 noon, 2:00pm-5:00pm
Thu: 1:00pm-5:00pm
Fri: 1:00pm-5:00pm
Sat: Closed
Sun: Closed', -19.662302, 147.415031, 'Burdekin', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ded59895-6d74-5da8-9917-1ddcfc5e155f', 'Burke Shire Library', 'https://www.burke.qld.gov.au/Our-Services/Library', 'Shire Office, Burketown 4830', 'Mon: 9:00am-4:00pm
Tue: 9:00am-4:00pm
Wed: 9:00am-4:00pm
Thu: 9:00am-4:00pm
Fri: 9:00am-4:00pm
Sat: Closed
Sun: Closed', -17.740674, 139.546762, 'Burke', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('044fc795-3aa5-51f2-9fec-4506babe7ecb', 'Babinda Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', '24 Munro Street, Babinda 4861', 'Mon: 9:00am-12:30pm, 1:30pm-5:00pm
Tue: 9:00am-12:30pm, 1:30pm-5:00pm
Wed: 9:00am-12:30pm, 1:30pm-5:00pm
Thu: 9:00am-12:30pm, 1:30pm-5:00pm
Fri: 9:00am-12:30pm, 1:30pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.344195, 145.923834, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('be85d64f-e3dc-570d-86db-d316dc8f94ed', 'City Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', '151 Abbott Street, Cairns 4870', 'Mon: 9:00am-6:00pm
Tue: 9:00am-6:00pm
Wed: 9:00am-6:00pm
Thu: 9:00am-6:00pm
Fri: 9:00am-6:00pm
Sat: 9:00am-12:00 noon
Sun: 9:00am-12:00 noon', -16.920195, 145.775372, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('34dfade0-acee-5866-9614-efde63c04738', 'Earlville Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', 'Shop 128, Earlville Shopping Town, Earlville 4870', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: 9:00am-5:30pm
Sat: 9:00am-12:00 noon
Sun: Closed', -16.944034, 145.740127, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('6fb14b05-9a0b-5edc-a9e5-673bf89aa7b0', 'Edmonton Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', '175 Bruce Highway, Edmonton 4868', 'Mon: 9:30am-12:30pm, 1:30pm-5:30pm
Tue: 9:30am-12:30pm, 1:30pm-5:30pm
Wed: 9:30am-12:30pm, 1:30pm-5:30pm
Thu: 9:30am-12:30pm, 1:30pm-5:30pm
Fri: 9:30am-12:30pm, 1:30pm-5:30pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.01743, 145.74354, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ca7a667b-990f-5153-a738-93376e1dff21', 'Gordonvale Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', '88 Norman Street, Gordonvale 4865', 'Mon: 9:00am-6:00pm
Tue: 9:00am-6:00pm
Wed: 9:00am-6:00pm
Thu: 9:00am-6:00pm
Fri: 9:00am-6:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.093179, 145.786004, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('6d13fff8-b634-5dcd-9093-1bba144c988c', 'Manunda Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', 'Raintrees Shopping Centre, Manunda 4870', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: 9:00am-5:30pm
Sat: 9:00am-12:00 noon
Sun: Closed', -16.926743, 145.74096, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('bfbce61a-32d5-5c7d-9dda-1b074ea2f9dc', 'Smithfield Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', '70 Cheviot Street, Smithfield 4878', 'Closed until further notice', -16.815474, 145.69415, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('93361cf0-6446-51a9-96ba-62af945a46b3', 'Stratford Library', 'https://www.cairns.qld.gov.au/library/using-the-library/locations-hours', '11 Kamerunga Road, Stratford 4870', 'Mon: 9:00am-6:00pm
Tue: 9:00am-6:00pm
Wed: 9:00am-6:00pm
Thu: 9:00am-6:00pm
Fri: 9:00am-6:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -16.875354, 145.732457, 'Cairns', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('a633a8dd-6b42-5ed2-9107-92318669192f', 'Karumba Library', 'http://www.carpentaria.qld.gov.au/visitor-information-centres-libraries', '150 Walker Street, Karumba 4891', 'Mon: 9:00am-1:00pm
Tue: 9:00am-1:00pm
Wed: 9:00am-1:00pm
Thu: 9:00am-1:00pm
Fri: 9:00am-1:00pm
Sat: Closed
Sun: Closed', -17.48527, 140.842185, 'Carpentaria', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('a2c4d7f4-1fc2-5c77-bf75-2b035d94b543', 'Normanton Library', 'http://www.carpentaria.qld.gov.au/visitor-information-centres-libraries', 'Cnr Caroline and Landsborough Streets, Normanton 4890', 'Mon: 9:00am-12:00pm, 1:00-4:30pm
Tue: 9:00am-12:00pm, 1:00-4:30pm
Wed: 9:00am-12:00pm, 1:00-4:30pm
Thu: 9:00am-12:00pm, 1:00-4:30pm
Fri: 9:00am-12:00pm, 1:00-4:30pm', -17.667763, 141.08119, 'Carpentaria', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('f7f954c2-688d-5470-9ddb-993b24c49779', 'Cardwell Library', 'https://www.cassowarycoast.qld.gov.au/Living-Here/Community-Support/Accessibility-Directory/Cardwell-Library', '4 Balliol Street, Cardwell 4849', 'Mon: 10:00am-5:00pm
Tue: 9:00am-1:00pm / 2:00pm-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -18.267564, 146.028734, 'Cassowary Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('cb79f821-9923-5cec-9c7d-49e76bdc18b0', 'Innisfail Library', 'https://www.cassowarycoast.qld.gov.au/Our-Council/About-Council/Contact-Us', '49 Rankin Street, Innisfail 4860', 'Mon: 10:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.522594, 146.030731, 'Cassowary Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('494d4243-6bd7-547e-aee2-40c155600170', 'Mission Beach Library', 'https://www.cassowarycoast.qld.gov.au/Our-Council/About-Council/Contact-Us', '2018 Tully-Mission Beach Drive, Wongaling Beach 4852', 'Mon: 10:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.89585, 146.091217, 'Cassowary Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('5b8ef952-d42d-5977-bbe3-7ea0de4fdfc4', 'Tully - Dorothy Jones Library', 'https://www.cassowarycoast.qld.gov.au/Our-Council/About-Council/Contact-Us', '34 Bryant Street, Tully 4854', 'Mon: 10:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.935228, 145.92346, 'Cassowary Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('5a9dba50-683d-5733-b8c7-03751c0bc6e1', 'Bauhinia Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', 'Bauhinia Downs Station, Bauhinia 4718', 'Mon: By appointment only
Tue: Closed
Wed: Closed
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -24.573833, 149.285511, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('91325cf1-6bde-5791-9d4c-1d6704dfe5cd', 'Blackwater Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', '14 Wey Street, Blackwater 4717', 'Mon: 9:00am-12:00 noon, 1:30pm-5:00pm
Tue: 9:00am-12:00 noon, 1:30pm-5:00pm
Wed: 9:00am-12:00 noon, 1:30pm-5:00pm
Thu: 9:00am-12:00 noon, 1:30pm-5:00pm
Fri: 9:00am-12:00 noon, 1:30pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -23.582936, 148.878066, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('af1fb20c-5254-53c8-ab17-75ec9e081d5e', 'Capella Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', '83 Peak Downs Street, Capella 4723', 'Mon: Closed
Tue: 1:00pm-5:00pm
Wed: 1:00pm-5:00pm
Thu: 9:00am-12:00 noon, 1:00pm-5:00pm
Fri: 9:00am - 12:00 noon, 1:00pm- 5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -23.086473, 148.023434, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('d567dd90-79d8-5128-babb-f8a28b3bc476', 'Dingo Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', '10 Normanby Street, Dingo 4702', 'Mon: Closed
Tue: Closed
Wed: 9:00am-12:30pm, 1:30pm-4:45pm
Thu: Closed
Fri: 9:00am-12:30pm, 1:30pm-4:45pm
Sat: Closed
Sun: Closed', -23.646962, 149.332728, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9e65ad82-2ac0-58bb-8b92-f83dea51dceb', 'Duaringa Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', '12 William Street, Duaringa, Duaringa 4712', 'Mon: 9am-1pm, 2pm-4:45pm
Tue: 9am-1pm, 2pm-4:45pm
Wed: Closed
Thu: 9am-1pm, 2pm-4:45pm
Fri: Closed
Sat: Closed
Sun: Closed', -23.717392, 149.672509, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('411b30ed-963f-5c74-beb0-ac2d788f24a8', 'Emerald Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', '44 Borilla Street, Emerald 4720', 'Mon: 10:00am-6:00pm
Tue: 10:00am-6:00pm
Wed: 10:00am-6:00pm
Thu: 10:00am-6:00pm
Fri: 10:00am-6:00pm
Sat: 10:00am-1:00pm
Sun: Closed', -23.525333, 148.162377, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('00cac324-2331-5a34-a699-2f41f5851135', 'Gemfields Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', '7 Burridge Road, Rubyvale 4702', 'Mon: Closed
Tue: 10:00am-2:00pm
Wed: Closed
Thu: 12:00 noon-4:00pm
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -23.419977, 147.699862, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('a6deacbe-30e2-5b70-9cc5-26fce45243ca', 'Rolleston Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', 'Planet Street, Rolleston 4702', 'Mon: 8:45am-12:30pm, 1:00pm-4:30pm
Tue: 8:45am-12:30pm, 1:00pm-4:30pm
Wed: 8:45am-12:30pm, 1:00pm-4:30pm
Thu: 8:45am-12:30pm, 1:00pm-4:30pm
Fri: 8:45am-12:30pm, 1:00pm-4:30pm
Sat: Closed
Sun: Closed', -24.462502, 148.623315, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('bd1f53f1-dd6b-54dc-b267-f84452b52a0b', 'Springsure Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', '27 Eclipse Street, Springsure 4722', 'Mon: 9:00am-1:00pm, 2:00pm-5:00pm
Tue: 9:00am-1:00pm, 2:00pm-5:00pm
Wed: 9:00am-1:00pm, 2:00pm-5:00pm
Thu: 9:00am-1:00pm, 2:00pm-5:00pm
Fri: 9:00am-1:00pm, 2:00pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -24.113775, 148.088736, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('4c6497cf-2989-55bb-9b11-5f76de9e6771', 'Tieri Library', 'https://chrc.qld.gov.au/community-services/facilities-recreation/libraries/', 'Cnr Grasstree and Anncrouye Streets, Tieri 4709', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -23.034578, 148.34569, 'Central Highlands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('40e59b44-0fb1-549e-b727-167d718f6bb6', 'Charters Towers Excelsior Library', 'https://www.charterstowers.qld.gov.au/Community/Library/Library-information', '130 Gill Street, Charters Towers 4820', 'Mon: 10:00am-5:00pm
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: 9:30am-1:00pm
Sun: Closed', -20.076807, 146.261319, 'Charters Towers', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('476b4261-3d4c-50a7-8f01-1ed277b48290', 'Winifred Fisher Knowledge Centre', 'https://cherbourg.qld.gov.au/community/indigenous-knowledge-centre/', 'Barambah Avenue, Cherbourg 4605', 'Mon: 8:00am-4:30pm
Tue: 8:00am-4:30pm
Wed: 8:00am-4:30pm
Thu: 8:00am-4:30pm
Fri: 8:00am-12:00 noon
Sat: Closed
Sun: Closed', -26.290512, 151.954022, 'Cherbourg', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('afc3b2cc-5793-5f18-b51b-1e78a7f7e07e', 'Cloncurry Bob McDonald Library', 'https://www.cloncurry.qld.gov.au/Our-Community/Facilities-and-Venues/Library', '43 Scarr Street, Cloncurry 4824', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -20.705489, 140.507012, 'Cloncurry', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('b9a8c697-19eb-591a-b736-8670303a213a', 'Bloomfield Library', 'https://www.cook.qld.gov.au/cook-shire-libraries/bloomfield-library/', '24 Third Street, Ayton 4895', 'Mon: Closed
Tue: Closed
Wed: 9:00am-3.30pm
Thu: Closed
Fri: Closed
Sat: 9:00am-12:30pm
Sun: Closed', -15.92221, 145.352361, 'Cook', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('ba7cb0ff-a137-51bb-aa89-9d6c09f3d610', 'Coen Library', 'https://www.cook.qld.gov.au/cook-shire-libraries/coen-library/', 'JS Love Building, Coen 4892', 'Mon: 2.00pm-4.00pm
Tue: Closed
Wed: Closed
Thu: Closed 
Fri: Closed
Sat: Closed
Sun: Closed', -13.94488, 143.20331, 'Cook', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('2e230a65-2da9-5065-8184-4e669efde5ff', 'Cooktown Library', 'https://www.cook.qld.gov.au/cook-shire-libraries/cooktown-library/', '33 Helen Street, Cooktown 4895', 'Mon: 10:00am-12.30pm, 1:30pm-5:00pm
Tue: 10:00am-12.30pm, 1:30pm-5:00pm
Wed: 10:00am-12:30pm, 1:30pm-5:00pm
Thu: 10:00am-12.30pm, 1:30pm-5:00pm
Fri: 10:00am-12.30pm, 1:30pm-5:00pm
Sat: 9:00am-12:30pm
Sun: Closed', -15.471042, 145.249262, 'Cook', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('e8c601df-0908-58aa-803c-fc8863a539e9', 'Lakeland Library', 'https://www.cook.qld.gov.au/cook-shire-libraries/lakeland-library/', 'Lakeland Community Hall, Lakeland 4871', 'Mon: Closed
Tue: 10:00am - 4:00pm
Wed: Closed
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -15.85867, 144.855137, 'Cook', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('17c8e09f-b1e5-5e9e-a5e9-bb830bcdad5a', 'Croydon Library', 'https://croydon.qld.gov.au/about-council/council-information/right-to-information/publication-scheme/our-services', '63 Samwell Street, Croydon 4871', 'Mon: 8:30am-4:00pm
Tue: 8:30am-4:00pm
Wed: 8:30am-4:00pm
Thu: 8:30am-4:00pm
Fri: 8:30am-4:00pm
Sat: Closed
Sun: Closed', -18.204104, 142.244202, 'Croydon', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('e0d7f152-23a5-53c7-9a69-4cd1ead657cd', 'Bedourie Library', 'https://www.diamantina.qld.gov.au/Community/Community-Spaces/Libraries', '13 Herbert Street, Bedourie 4829', 'Mon: 8:30am-4:30pm
Tue: 3:00pm -4:30pm
Wed: 3:00pm -4:30pm
Thu: 3:00pm -4:30pm
Fri: 3:00pm -4:30pm
Sat: Closed
Sun: Closed', -24.361125, 139.470514, 'Diamantina', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('13a66446-1e45-5ff3-9157-eeb630843665', 'Birdsville Library', 'https://www.diamantina.qld.gov.au/Community/Community-Spaces/Libraries', '29 Burt Street, Birdsville 4482', 'Mon: Closed
Tue: 8:30am-12pm, 1pm-2:30pm
Wed: 8:30am-12pm, 1pm-2:30pm
Thu: 8:30am-12pm, 1pm-2:30pm
Fri: 8:30am-12pm, 1pm-2:30pm
Sat: Closed
Sun: Closed', -25.901047, 139.351934, 'Diamantina', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('ef34cc47-c85c-5d8b-98c4-05c520502d65', 'Mossman Library', 'https://douglas.qld.gov.au/libraries/locations/', '14 Mill Street, Mossman 4873', 'Mon: 10:00am-5:00pm
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -16.458913, 145.375106, 'Douglas', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('9cb1f38b-59bc-5ffd-9a3d-8bbe55bc81fb', 'Port Douglas Library', 'https://douglas.qld.gov.au/libraries/locations/', 'Port Douglas Community Hall, Port Douglas 4877', 'Mon: 9:00am-1:00pm 1:30pm-4:00pm
Tue: 9:00am-1:00pm 1:30pm-4:00pm
Wed: 9:00am-1:00pm 1:30pm-4:00pm
Thu: 9:00am-1:00pm 1:30pm-4:00pm
Fri: 9:00am-1:00pm 1:30pm-4:00pm
Sat: Closed
Sun: Closed', -16.485202, 145.464226, 'Douglas', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('1c7f0fce-e22a-5373-9647-77e1db6e770b', 'Georgetown Library', 'https://etheridge.qld.gov.au/library-services/library-services-1', 'TerrEstrial Information Centre, Georgetown 4871', 'Mon: 8:30am-4:00pm
Tue: 8:30am-4:00pm
Wed: 8:30am-4:00pm
Thu: 8:30am-4:00pm
Fri: 8:30am-4:00pm
Sat: 8:30am-4:00pm, April to October
Sun: 8:30am-4:00pm, April to October', -18.290788, 143.548648, 'Etheridge', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('b877e3dd-144a-582d-ba90-d4bba34e039a', 'Flinders Library', 'https://www.flinders.qld.gov.au/Community-and-Environment/Facilities-and-Recreation/Council-Facilities/Flinders-Shire-Public-Library', 'Cnr Gray Street and Brodie Street, Hughenden 4821', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -20.843157, 144.200747, 'Flinders', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('3ab2e6c1-e7b4-5a9f-ba12-996c6ca67a5a', 'Burrum Heads Library', 'https://www.frasercoast.qld.gov.au/libraries-location-and-hours', 'Burrum Heads Road, 22 Burrum Heads Rd 4659', 'Mon: Closed
Tue: 9:00am-1:00pm, 2:00pm-5:00pm 
Wed: 9:00am-1:00pm, 2:00pm-5:00pm 
Thu: 9:00am-1:00pm, 2:00pm-5:00pm 
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -25.185641, 152.612736, 'Fraser Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('5dc996de-300c-5cdb-a0f5-e01a2fbc8dc3', 'Hervey Bay Library', 'https://www.frasercoast.qld.gov.au/libraries-location-and-hours', '23 Main Street, Pialba 4655', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-6:00pm
Fri: 9:00am-4:00pm
Sat: 9:00am-4:00pm
Sun: Closed', -25.286122, 152.83776, 'Fraser Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('26871885-2ad4-5fd3-b3b3-edeadf32cd8a', 'Howard Library', 'https://www.frasercoast.qld.gov.au/libraries-location-and-hours', '56 Steley Street, Howard 4659', 'Mon: Closed
Tue: 9:00am-1:00pm, 2:00pm-5:00pm 
Wed: 9:00am-1:00pm, 2:00pm-5:00pm 
Thu: 9:00am-1:00pm, 2:00pm-5:00pm 
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -25.318076, 152.56281, 'Fraser Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ac44ecbe-14aa-56dc-ae5a-3b5090be9d70', 'John Anderson Library Maryborough', 'https://www.frasercoast.qld.gov.au/libraries-location-and-hours', '127-129 Bazaar Street, Maryborough 4650', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-6:00pm
Thu: 9:00am-6:00pm
Fri: 9:00am-4:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -25.539837, 152.702419, 'Fraser Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('e8e6d254-1669-5926-b919-b034c0e6f2fc', 'Tom Gee Memorial Library and Community Centre', 'https://www.frasercoast.qld.gov.au/libraries-location-and-hours', 'Forgan Terrace, Tiaro 4650', 'Mon: 8:30am-1:00pm, 2:00pm-4:30pm
Tue: 8:30am-1:00pm, 2:00pm-4:30pm
Wed: 8:30am-1:00pm, 2:00pm-4:30pm
Thu: 8:30am-1:00pm, 2:00pm-4:30pm
Fri: 8:30am-1:00pm, 2:00pm-4:30pm
Sat: 9:00am-12:00 noon
Sun: Closed', -25.728076, 152.580998, 'Fraser Coast', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('7ceb521a-adee-5cfa-bd90-6517466f08e5', 'Agnes Water Library', 'https://www.gladstone.qld.gov.au/Things-To-Do/Gladstone-Regional-Libraries/About-Us/Our-Libraries/Agnes-Water-Library', '71 Springs Road, Agnes Water 4677', 'Mon: 9:00am-1:00pm, 2:00-5:00pm
Tue: 9:00am-1:00pm, 2:00-5:00pm
Wed: 9:00am-1:00pm, 2:00-5:00pm
Thu: 9:00am-1:00pm, 2:00-5:00pm
Fri: 9:00am-1:00pm, 2:00-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -24.212068, 151.910282, 'Gladstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('e2f28a50-5d3d-5805-8ea9-af52e2436803', 'Boyne Island Library', 'https://www.gladstone.qld.gov.au/Things-To-Do/Gladstone-Regional-Libraries/About-Us/Our-Libraries/Boyne-Island-Library', 'Cnr Wyndham & Hayes Avenue, Boyne Island 4680', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: 9:00am-5:30pm
Sat: 9:00am-4:00pm
Sun: Closed', -23.94581, 151.353704, 'Gladstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('a05d59f5-3d7d-5e1c-a8fc-c5cc1b1b681a', 'Calliope Library', 'https://www.gladstone.qld.gov.au/Council/About-Council/Contact-Us/Calliope-Library-and-Transaction-Centre', 'Don Cameron Drive, Calliope 4680', 'Mon: 8:30am-5:00pm
Tue: 8:30am-5:00pm
Wed: 8:30am-5:00pm
Thu: 8:30am-5:00pm
Fri: 8:30am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -23.999604, 151.211367, 'Gladstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('8b1860ce-b546-50f0-88df-6862401d3643', 'Gladstone City Library', 'https://www.gladstone.qld.gov.au/Things-To-Do/Gladstone-Regional-Libraries/About-Us/Our-Libraries/Gladstone-City-Library', '39 Goondoon Street, Gladstone 4680', 'Mon: 9:00am-5:45pm
Tue: 9:00am-5:45pm
Wed: 9:00am-5:45pm
Thu: 9:00am-5:45pm
Fri: 9:00am-5:45pm
Sat: 9:00am-4:00pm
Sun: Closed', -23.841183, 151.253808, 'Gladstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('cf30bf41-b35e-520e-bcaa-b043e77b0212', 'Miriam Vale Library', 'https://www.gladstone.qld.gov.au/Things-To-Do/Gladstone-Regional-Libraries/About-Us/Our-Libraries/Miriam-Vale-Library', '41 Blomfield Street, Miriam Vale 4677', 'Mon: 9:00am-1:00pm, 2:00pm-5:00pm
Tue: 9:00am-1:00pm, 2:00pm-5:00pm
Wed: 9:00am-1:00pm, 2:00pm-5:00pm
Thu: 9:00am-1:00pm, 2:00pm-5:00pm
Fri: 9:00am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -24.32801, 151.559991, 'Gladstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('2046098c-ccf9-5f22-81d1-470a19e75077', 'Mt Larcom Library', 'https://www.gladstone.qld.gov.au/Things-To-Do/Gladstone-Regional-Libraries/About-Us/Our-Libraries', 'Raglan Street, Mount Larcom 4695', 'Mon: 9:00am-1:00pm, 2:00pm-5:00pm
Tue: 9:00am-1:00pm, 2:00pm-5:00pm
Wed: 9:00am-1:00pm, 2:00pm-5:00pm
Thu: 9:00am-1:00pm, 2:00pm-5:00pm
Fri: 9:00am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -23.810221, 150.978386, 'Gladstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ed60ccac-e94a-5517-84a2-3cc19e1aef67', 'The Precinct Library', 'https://www.gladstone.qld.gov.au/Things-To-Do/Gladstone-Regional-Libraries/About-Us/Our-Libraries', '1 Pengelly Street, West Gladsone 4680', 'Mon: 8:15am-4:30pm
Tue: 8:15am-4:30pm
Wed: 8:15am-4:30pm
Thu: 8:15am-4:30pm
Fri: 8:15am-4:30pm
Sat: Closed
Sun: Closed', -23.87023, 151.25081, 'Gladstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('eda556f5-c34a-5c41-8980-8f96beff2565', 'Goondiwindi Library', 'https://www.grc.qld.gov.au/Residents/Libraries/Find-your-Library', '100 Marshall Street, Goondiwindi 4390', 'Mon: 8:30am-4:30pm 
Tue: 8:30am-4:30pm 
Wed: 8:30am-4:30pm 
Thu: 8:30am-4:30pm 
Fri: 8:30am-4:30pm 
Sat: 9:00am-1:00pm
Sun: Closed', -28.5471, 150.3067, 'Goondiwindi', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('a7ef15c2-8bec-5eab-b974-e76909b3e493', 'Inglewood Library', 'https://www.grc.qld.gov.au/Residents/Libraries/Find-your-Library', 'Civic Centre, Inglewood 4387', 'Mon: 8:30am-12:00pm, 1:00pm-4:30pm
Tue: 8:30am-12:00pm, 1:00pm-4:30pm
Wed: 8:30am-12:00pm, 1:00pm-4:30pm
Thu: 8:30am-12:00pm, 1:00pm-4:30pm
Fri: 8:30am-12:00pm, 1:00pm-4:30pm
Sat: Closed
Sun: Closed', -28.41421, 151.081941, 'Goondiwindi', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('08c71ce0-1684-5ff2-8f5d-8d80b5132172', 'Texas Library', 'https://www.grc.qld.gov.au/Residents/Libraries/Find-your-Library', '50 High Street, Texas 4385', 'Mon: 8:30am-12:00noon, 1:00pm-4:30pm
Tue: 8:30am-12:00noon, 1:00pm-4:30pm
Wed: 8:30am-12:00noon, 1:00pm-4:30pm
Thu: 8:30am-12:00noon, 1:00pm-4:30pm
Fri: 8:30am-12:00noon, 1:00pm-4:30pm
Sat: Closed
Sun: Closed', -28.854785, 151.167326, 'Goondiwindi', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('4776c4e7-504a-5952-97d8-2e3cbddef1c0', 'Goomeri Library', 'https://library.gympie.qld.gov.au/my-library', '5 Moore Street, Goomeri 4601', 'Mon: Closed
Tue: 9:00am-12:00 noon
Wed: 9:00am-12:00 noon
Thu: 2:00pm-5:00pm
Fri: 2:00pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.181678, 152.067429, 'Gympie', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('5b32497c-e6f6-5796-bae2-8599b0a7b2ca', 'Gympie Library', 'https://library.gympie.qld.gov.au/my-library', '8-14 Mellor Street, Gympie 4570', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-7:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.189647, 152.665471, 'Gympie', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('404134f8-04f8-551e-815d-cb1872ba41df', 'Imbil Library', 'https://library.gympie.qld.gov.au/my-library', '123-125 Yabba Road, Imbil 4570', 'Mon: Closed
Tue: 9:30am-12:30pm
Wed: 2:00pm-5:00pm
Thu: 9:30am-12:30pm
Fri: 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -26.459252, 152.677301, 'Gympie', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('6187a7db-c747-5bba-8fce-798412ff97f2', 'Kilkivan Library', 'https://library.gympie.qld.gov.au/my-library', '31 Bligh Street, Kilkivan 4600', 'Mon: 9:00am-12:00 noon
Tue: 2:00pm-5:00pm
Wed: 2:00pm-5:00pm
Thu: 9:00am-12:00 noon
Fri: 9:00am-12:00 noon
Sat: Closed
Sun: Closed', -26.086272, 152.239995, 'Gympie', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('de51e2c4-e7ac-523b-b280-13cdb774704a', 'Rainbow Beach Library', 'https://library.gympie.qld.gov.au/my-library', 'Rainbow Beach Community Hall, Rainbow Beach 4581', 'Mon: 9:30am-12:30pm
Tue: Closed
Wed: 2:00pm-5:00pm
Thu: 9:30am-12:30pm
Fri: 2:00pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -25.905662, 153.090044, 'Gympie', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9a51a76f-99f3-53a8-a599-a49198514a1e', 'Tin Can Bay Library', 'https://library.gympie.qld.gov.au/my-library', '47 Tin Can Bay Road, Tin Can Bay 4580', 'Mon: 9:00am-12:30pm
Tue: 9:00am-5:00pm
Wed: 9:00am-12:30pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 8:30-11:30am
Sun: Closed', -25.914805, 153.005879, 'Gympie', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9e7ef0b1-f17c-575b-84a0-3ae6f490de97', 'Halifax Library', 'https://www.library.hinchinbrook.qld.gov.au/about', '15 Macrossan Street, Halifax 4850', 'Mon: 1:00pm-5:00pm
Tue: Closed
Wed: 9:00am-12:00 noon
Thu: Closed
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -18.580047, 146.284472, 'Hinchinbrook', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('b68954e7-868e-5bd7-bd96-f23c567efdbd', 'Hinchinbrook Shire Library', 'https://www.library.hinchinbrook.qld.gov.au/', '73-75 McIlwraith Street, Ingham 4850', 'Mon: 10:00am-4:00pm
Tue: 10:00am-4:00pm
Wed: 10:00am-4:00pm
Thu: 10:00am-6:00pm
Fri: 10:00am-4:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -18.652078, 146.152797, 'Hinchinbrook', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('8b97dbaa-39e5-582e-b50e-0f753428b82c', 'Hope Vale Indigenous Knowledge Centre', 'https://www.hopevale.qld.gov.au/Community/Social-Services/IKC', '5 Muni Street, via Cooktown 4895', 'Mon: 8:30am-3:00pm
Tue: 8:30am-3:00pm
Wed: 8:30am-3:00pm
Thu: 8:30am-3:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -15.294597, 145.1099, 'Hope Vale', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('f3670ae7-68f7-5aa8-8187-a4af286a3fb5', 'Karalee Library Pod', 'https://www.ipswichlibraries.com.au/karalee-library-pod/', '39/51 Junction Rd, Chuwar 4306', 'Mon: always open
Tue: always open
Wed: always open
Thu: always open
Fri: always open
Sat: always open
Sun: always open', -27.570631, 152.798618, 'Ipswich', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('132c8407-2d3d-52ae-b6d7-31799dd32d91', 'Carmila Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library', '16 Music Street, Carmila 4739', 'Mon: 8:30am-12:00pm, 12:30pm -5:00pm
Tue: Closed
Wed: Closed
Thu: 8:30am-12:00pm, 12:30pm -5:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -21.909035, 149.412301, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('30129cde-f948-5088-a731-68aee381ed53', 'Clermont Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library/Clermont-Library', 'Cnr Karmoo and Herschel Street, Clermont 4721', 'Mon: 8:30am-1:00pm, 1:30pm-5:00pm
Tue: 8:30am-1:00pm, 1:30pm-5:00pm
Wed: 8:30am-1:00pm, 1:30pm-5:00pm
Thu: 8:30am-1:00pm, 1:30pm-5:00pm
Fri: 8:30am-1:00pm, 1:30pm-5:00pm
Sat: Closed
Sun: Closed', -22.825812, 147.642152, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('5286381c-2fc5-54fc-a473-bad33d3a877a', 'Dysart Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library', 'Shannon Crescent, Dysart 4745', 'Mon: 8.30am-1:00pm, 1:30pm-5:00pm
Tue: 8.30am-1:00pm, 1:30pm-5:00pm
Wed: 8.30am-1:00pm, 1:30pm-5:00pm
Thu: 8.30am-1:00pm, 1:30pm-5:00pm
Fri: 8.30am-1:00pm, 1:30pm-5:00pm
Sat: Closed
Sun: Closed', -22.587905, 148.351452, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('03dbc476-c44b-5092-859c-cce432bd321f', 'Glenden Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library', 'Glenden Shopping Centre, Glenden 4743', 'Mon: 8.30am-12:30pm, 1:00pm-5:00pm
Tue: 8.30am-12:30pm, 1:00pm-5:00pm
Wed: 8.30am-12:30pm, 1:00pm-5:00pm
Thu: 8.30am-12:30pm, 1:00pm-5:00pm
Fri: 8.30am-12:30pm, 1:00pm-5:00pm
Sat: Closed
Sun: Closed', -21.357266, 148.115916, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('df05ec47-2491-53dc-9dd7-c31b48ca1a5d', 'Middlemount Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library/Middlemount-Library', 'Middlemount Shopping Mall, Middlemount 4746', 'Mon: 8.30am-12:00pm, 1:00pm-5:00pm
Tue: 8.30am-12:00pm, 1:00pm-5:00pm
Wed: 8.30am-12:00pm, 1:00pm-5:00pm
Thu: 8.30am-12:00pm, 1:00pm-5:00pm
Fri: 8.30am-12:00pm, 1:00pm-5:00pm
Sat: Closed
Sun: Closed', -22.809682, 148.699619, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('60a0fd1e-8365-537f-8cae-b34181b05ba3', 'Moranbah Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library/Moranbah-Library', 'Grosvenor Complex, Moranbah 4744', 'Mon: 8:30am-5:00pm
Tue: 8:30am-5:00pm
Wed: 8:30am-5:00pm
Thu: 8:30am-5:00pm
Fri: 8:30am-5:00pm
Sat: Closed
Sun: Closed', -22.00052, 148.046968, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('1b94b694-7bd4-5bbe-98bd-991687d641d2', 'Nebo Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library', '10 Reynolds Street, Nebo 4742', 'Mon: 8.30am-12:30pm, 1:00pm-5:00pm
Tue: 8.30am-12:30pm, 1:00pm-5:00pm
Wed: 8.30am-12:30pm, 1:00pm-5:00pm
Thu: 8.30am-12:30pm, 1:00pm-5:00pm
Fri: 8.30am-12:30pm, 1:00pm-5:00pm
Sat: Closed
Sun: Closed', -21.688984, 148.689027, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('79a3b346-90ee-5f64-88eb-69cfdfe8c453', 'St Lawrence Library', 'https://www.isaac.qld.gov.au/Facilities/Libraries/Local-Libraries-Services/Find-my-library/St-Lawrence-Library', '22 Railway Parade, St Lawrence 4707', 'Mon: Closed
Tue: 9:00am-12:00pm, 12.30pm-4:00pm
Wed: 9:00am-12:00pm, 12.30pm-4:00pm
Thu: Closed
Fri: 9:00am-12:00pm, 12.30pm-4:00pm
Sat: Closed
Sun: Closed', -22.35097, 149.523221, 'Isaac', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('e2c0776a-8eaa-5771-a88c-ce66c9b689bc', 'Byfield Library', 'https://www.livingstone.qld.gov.au/Places-and-Spaces/Community-Facilities/Libraries', 'Raspberry Creek Homestead, Byfield 4703', 'Mon: Closed
Tue: 2:00pm-5:00pm
Wed: Closed
Thu: Closed
Fri: 9:00am-12:00 noon
Sat: Closed
Sun: Closed', -22.83515, 150.642509, 'Livingstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9dfede00-f2b4-5458-a9d1-893c8689bbb1', 'Emu Park Library', 'https://www.livingstone.qld.gov.au/Places-and-Spaces/Community-Facilities/Libraries', '7 Hill Street, Emu Park 4710', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -23.256404, 150.82698, 'Livingstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('7722055f-2c6c-597e-a756-2f3d2d852889', 'Marlborough Library', 'https://www.livingstone.qld.gov.au/Places-and-Spaces/Community-Facilities/Libraries', 'Marlborough Historical Museum, Marlborough 4705', 'Tue: Closed
Wed: 12:30pm-4:00pm
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -22.812767, 149.891606, 'Livingstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('a4b239fd-78de-5bfe-8ca8-6b1125077aa0', 'Yeppoon Library', 'https://www.livingstone.qld.gov.au/Places-and-Spaces/Community-Facilities/Libraries', '84 John Street, Yeppoon 4703', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00pm
Sun: Closed', -23.131303, 150.741348, 'Livingstone', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('31ad8bea-860f-5992-b17c-10321a4785b5', 'Lockhart River Indigenous Knowledge Centre', 'https://lockhart.qld.gov.au/council-facilities/library', 'Puchewoo Street, Lockhart River 4892', 'Mon: 10:00am-5:00pm
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: Closed
Sun: Closed', -12.785393, 143.343311, 'Lockhart River', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('7d635bd0-9025-5cfe-a0e6-99dfd5967c19', 'Ilfracombe Library', 'https://www.longreach.qld.gov.au/Services-and-Facilities/Libraries', '1 Devon Street, Ilfracombe 4727', 'Mon: 9:00am-12:00 noon, 1:00pm-4:45pm
Tue: 9:00am-12:00 noon, 1:00pm-4:45pm
Wed: 9:00am-12:00 noon, 1:00pm-4:45pm
Thu: 9:00am-12:00 noon, 1:00pm-4:45pm
Fri: 9:00am-12:00 noon, 1:00pm-4:45pm
Sat: Closed
Sun: Closed', -23.489579, 144.505476, 'Longreach', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('2b12d1af-cc2f-52c9-aec4-53fe3ad718bb', 'Isisford Library', 'https://www.longreach.qld.gov.au/Services-and-Facilities/Libraries', '20 Mary Street, Isisford 4731', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: Closed
Sun: Closed', -24.259128, 144.44145, 'Longreach', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('50c97173-38d2-5ac2-8473-a361f01f5eda', 'Longreach Library', 'https://www.longreach.qld.gov.au/Services-and-Facilities/Libraries', '106 Eagle Street, Longreach 4730', 'Mon: 9:00am-1:00pm, 2:00pm-5:00pm
Tue: 9:00am-1:00pm, 2:00pm-5:00pm
Wed: 9:00am-1:00pm, 2:00pm-5:00pm
Thu: 9:00am-1:00pm, 2:00pm-5:00pm
Fri: 12:30pm-5:00pm *Note: Longreach Library is open on Fridays, for parents / carers and children to attend First 5 Forever programs, from 9:30am to 11:30am*
Sat: 9:00am-12:00 noon
Sun: Closed', -23.441855, 144.249769, 'Longreach', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('debe7cbd-5aad-5322-91e3-2bfd24ea2153', 'Dudley Denny City Library', 'https://www.mackay.qld.gov.au/libraries', '134 Victoria Street, Mackay 4740', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 10:00am-7:00pm
Fri: 9:00am-5:30pm
Sat: 9:00am-2:00pm
Sun: 10:00am-2:00pm', -21.140655, 149.185153, 'Mackay', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('bcf7fc98-6462-5dfa-b90a-463f6a7ae22b', 'Gordon White Library', 'https://www.mackay.qld.gov.au/libraries', '54 Phillip Street, Mackay 4740', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 10:00am-7:00pm
Fri: 9:00am-5:30pm
Sat: 9:00am-2:00pm
Sun: Closed', -21.117168, 149.160209, 'Mackay', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('6b299104-7d4a-52b0-b91b-d448d3319360', 'Mirani Library', 'https://www.mackay.qld.gov.au/libraries', '16 Victoria Street, Mirani 4754', 'Mon: 1:00pm-5:00pm
Tue: 9:00am-5:00pm
Wed: 3:00pm - 6:00pm
Thu: 1:00pm-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -21.15982, 148.862922, 'Mackay', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('f1caa944-3c67-5dd8-bc6d-338795f20151', 'Sarina Library', 'https://www.mackay.qld.gov.au/libraries', '65 Broad Street, Sarina 4737', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -21.421461, 149.216765, 'Mackay', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('934ff737-fbee-563a-947a-97416febae18', 'Walkerston Library', 'https://www.mackay.qld.gov.au/libraries', '8 Creek Street, Walkerston 4751', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 10:00am-6:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -21.160705, 149.065167, 'Mackay', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('c2fb5da6-f309-586f-8653-c89e32ecd6d8', 'Mapoon Indigenous Knowledge Centre', 'https://www.slq.qld.gov.au/blog/mapoon-ideas-box-ikc', 'Main Road, Mapoon 4874', 'Mon: 9:00am - 4:30pm
Tue: 9:00am - 4:30pm
Wed: 9:00am - 4:30pm
Thu: 9:00am - 4:30pm
Fri: 9:00am - 1:00pm
Sat: Closed
Sun: Closed', -12.020739, 141.904672, 'Mapoon', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('f406b39c-379d-5fa2-b9f6-4dec0ba2900a', 'Injune Library', 'https://www.maranoa.qld.gov.au/library-services', 'Hutton Street, Injune 4454', 'Mon: 8:30am-12:00 noon, 1:00pm-5:00pm
Tue: 8:30am-12:00 noon, 1:00pm-5:00pm
Wed: 8:30am-12:00 noon, 1:00pm-5:00pm
Thu: 8:30am-12:00 noon, 1:00pm-5:00pm
Fri: 8:30am-12:00 noon, 1:00pm-5:00pm
Sat: Closed
Sun: Closed', -25.84481, 148.565497, 'Maranoa', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('1db33ce2-820f-5fcd-bcda-d4ed1ad6127f', 'Jackson Library', 'https://www.maranoa.qld.gov.au/library-services', 'Edward Street, Jackson 4426', 'Mon: Closed
Tue: Closed
Wed: 9:00am-3:30pm
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -26.643658, 149.627783, 'Maranoa', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('396d6e7d-7abd-5580-b292-a7973c2bd769', 'Mitchell Library', 'https://www.maranoa.qld.gov.au/library-services', 'Cambridge Street, Mitchell 4465', 'Mon: 9:00am-12:00 noon, 1:00pm-5:00pm
Tue: 9:00am-12:00 noon, 1:00pm-5:00pm
Wed: 9:00am-12:00 noon, 1:00pm-5:00pm
Thu: 9:00am-12:00 noon, 1:00pm-5:00pm
Fri: 9:00am-12:00 noon, 1:00pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.487009, 147.976323, 'Maranoa', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ef5a9ef8-d692-5781-9000-ec3bce8683d7', 'Mungallala Library', 'https://www.maranoa.qld.gov.au/library-services', 'Redford Street, Mungallala 4467', 'Mon: Closed
Tue: 3:00pm-5:30pm
Wed: Closed
Thu: Closed
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -26.446791, 147.543812, 'Maranoa', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('43bd1acb-badb-5100-8dc3-f3f5dca51021', 'Roma Library', 'https://www.maranoa.qld.gov.au/library-services', 'Roma Community Arts Centre, Roma 4455', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.572964, 148.788341, 'Maranoa', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('c224fdb3-5867-5bab-a513-863807e3b64e', 'Surat Library', 'https://www.maranoa.qld.gov.au/library-services', '62 Burrowes Street, Surat 4417', 'Mon: 9:00am-4:30pm
Tue: 9:00am-4:30pm
Wed: 9:00am-4:30pm
Thu: 9:00am-4:30pm
Fri: 9:00am-4:30pm
Sat: 10:00am-4:00pm
Sun: Closed', -27.151885, 149.067889, 'Maranoa', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('fcb66c6f-5881-5ae4-a543-619f38de8646', 'Wallumbilla Library', 'https://www.maranoa.qld.gov.au/library-services', 'Wallumbilla Library, Wallumbilla 4428', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: Closed
Sun: Closed', -26.585444, 149.186015, 'Maranoa', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('9d024052-90fb-5783-92d0-c4dba1d01e2a', 'Yuleba Library', 'https://www.maranoa.qld.gov.au/library-services', 'Stephenson Street, Yuleba 4427', 'Mon: 9:00am-12:00 noon, 1:00pm-5:00pm
Tue: 9:00am-12:00 noon, 1:00pm-5:00pm
Wed: 9:00am-12:00 noon, 1:00pm-5:00pm
Thu: 9:00am-12:00 noon, 1:00pm-5:00pm
Fri: 9:00am-12:00 noon, 1:00pm-5:00pm
Sat: Closed
Sun: Closed', -26.613201, 149.382648, 'Maranoa', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('bbe3de54-e27b-5c50-881e-4b5562fa7580', 'Chillagoe Library', 'https://msc.qld.gov.au/community/libraries/', 'The Hub, Chillagoe 4871', 'Mon: Closed
Tue: 1:30pm-5:00pm
Wed: 9:00am-12:00 noon
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -17.15396, 144.523378, 'Mareeba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('23e00ff6-ffcb-5615-9d11-4621e2e0471d', 'Dimbulah Library', 'https://msc.qld.gov.au/community/libraries/', 'Raleigh Street, Dimbulah 4872', 'Mon: Closed
Tue: 11:00am-5:00pm
Wed: Closed
Thu: Closed
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -17.148292, 145.112231, 'Mareeba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('f7192793-3c4f-56a3-bcac-f5fc24d05df0', 'Kuranda Library', 'https://msc.qld.gov.au/community/libraries/', 'Kuranda Community Precinct, Kuranda 4881', 'Mon: 10:00am-5:00pm
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: Closed
Sun: Closed', -16.82189, 145.639847, 'Mareeba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('91299cea-5fe5-5353-a756-a1aca6dc2ceb', 'Mareeba Library', 'https://msc.qld.gov.au/community/libraries/', '43 Anzac Avenue, Mareeba 4880', 'Mon: 10:00am-5:00pm
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.004021, 145.439957, 'Mareeba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('56e712c8-40d6-52ea-8c28-3305e5721605', 'Julia Creek Library', 'https://www.mckinlay.qld.gov.au/Community/Libraries', '56 Burke Street, Julia Creek 4823', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -20.657447, 141.743988, 'McKinlay', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('afa1d241-f372-5552-926b-062b6f9c169f', 'Mornington Island Digital IKC', 'https://www.mornington.qld.gov.au/goobalathaldin-knowledge-centre/', '1 Mission road, Gununa 4892', 'Mon: Closed
Tue: 12:00 noon-4:00pm
Wed: 12:00 noon-4:00pm
Thu: 12:00 noon-4:00pm
Fri: 12:00 noon-4:00pm
Sat: Closed
Sun: Closed', -16.463341, 139.144683, 'Mornington', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('63763fae-80f7-5505-bf16-4dfaeda45b24', 'Mount Isa City Library', 'https://www.mountisa.qld.gov.au/Arts-Leisure/Library', '23 West Street, Mount Isa 4825', 'Mon: 9:30am-5:30pm
Tue: 9:30am-5:30pm
Wed: 9:30am-5:30pm
Thu: 9:30am-5:30pm
Fri: 9:30am-5:30pm
Sat: 9:00am-1:00pm
Sun: Closed', -20.725502, 139.490674, 'Mount Isa', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ae4c3038-ef79-506a-a8b2-61b63c084a94', 'Augathella Library', 'https://www.murweh.qld.gov.au/Community-and-Services/Facilities/Library', 'Main Street, Augathella 4477', 'Mon: 8:30am-12:30pm, 1:30pm-4:30pm
Tue: 8:30am-12:30pm, 1:30pm-3:30pm
Wed: 8:30am-12:30pm, 1:30pm-4:30pm
Thu: 8:30am-12:30pm, 1:30pm-4:30pm
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed', -25.795093, 146.584437, 'Murweh', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('7feac814-82e6-5f15-a3ca-6fdf5e871c1f', 'Charleville Library', 'https://www.murweh.qld.gov.au/Community-and-Services/Facilities/Library', '94 Alfred Street, Charleville 4470', 'Mon: 9:00am-12:30pm, 1:00pm-4:30pm
Tue: 9:00am-12:30pm, 1:00pm-4:30pm
Wed: 9:00am-12:30pm, 1:00pm-4:30pm
Thu: 9:00am-12:30pm, 1:00pm-4:30pm
Fri: 9:00am-12:30pm, 1:00pm-4:30pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.40118, 146.239486, 'Murweh', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('b570b286-ef2f-5cba-9cba-74f70656486b', 'Morven Library', 'https://www.murweh.qld.gov.au/Community-and-Services/Facilities/Library', 'Warrego Highway, Morven 4468', 'Mon: Closed
Tue: 1:00pm-5:00pm
Wed: Closed
Thu: Closed
Fri: 8:00am-12:00 noon
Sat: Closed
Sun: Closed', -26.415336, 147.112513, 'Murweh', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('471517af-4c10-5917-8533-8620cac04503', 'Mary Ann Coconut Library (Napranum IKC)', 'https://www.napranum.qld.gov.au/our-community/shire-profile/', '320 Wa-Tyne Street, Weipa 4874', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -12.686957, 141.888786, 'Napranum', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('8340c60e-f7fe-52c9-b1be-a9b94f5ba0d5', 'Cooroy Library', 'https://www.libraries.noosa.qld.gov.au/my-library/opening-times/', '9 Maple St, Cooroy 4563', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: 9:00am-5:30pm
Sat: 9:00am-1:00pm
Sun: Closed', -26.415519, 152.910751, 'Noosa', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('464fc7ed-8e03-5a4b-bba1-07400d04d8a0', 'Noosaville Library', 'https://www.libraries.noosa.qld.gov.au/my-library/opening-times/', '7 Wallace Drive, Noosaville 4566', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: 9:00am-5:30pm
Sat: 9:00am-3:00pm
Sun: 10:00am-2:00pm', -26.401172, 153.049942, 'Noosa', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('f8c1e0db-da70-5bc4-aeef-fdce6f29f78f', 'Biggenden Library', 'https://northburnett.qld.gov.au/libraries/', '47 Edward Street, Biggenden 4621', 'Mon: 10:00am-2:00pm
Tue: 10:00am-2:00pm
Wed: 10:00am-2:00pm
Thu: 10:00am-2:00pm
Fri: 10:00am-2:00pm
Sat: Closed
Sun: Closed', -25.510587, 152.04396, 'North Burnett', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('81006ba0-fc48-5318-a085-bac82c365503', 'Eidsvold Library', 'https://northburnett.qld.gov.au/libraries/', '36 Moreton Street, Eidsvold 4627', 'Mon: 8:30am-11:30am, 12:30pm-4:30pm
Tue: 8:30am-11:30am, 12:30pm-4:30pm
Wed: 8:30am-11:30am, 12:30pm-4:30pm
Thu: 8:30am-11:30am, 12:30pm-4:30pm
Fri: 8:30am-11:30am, 12:30pm-4:30pm
Sat: Closed
Sun: Closed', -25.370251, 151.121959, 'North Burnett', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('7a1264c7-38a5-53b8-8970-89d93062cace', 'Gayndah Library', 'https://northburnett.qld.gov.au/libraries/', '34 Capper Street, Gayndah 4625', 'Mon: 8:30am-11:30am, 12:30pm-4:30pm
Tue: 8:30am-11:30am, 12:30pm-4:30pm
Wed: 8:30am-11:30am, 12:30pm-4:30pm
Thu: 8:30am-11:30am, 12:30pm-4:30pm
Fri: 8:30am-11:30am, 12:30pm-4:30pm
Sat: Closed
Sun: Closed', -25.62568, 151.610684, 'North Burnett', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('c234319f-29b5-5335-a215-e4295844290d', 'Monto Library', 'https://northburnett.qld.gov.au/libraries/', '50 Newton Street, Monto 4630', 'Mon: 8:30am-11:30am, 12:30pm-4:30pm
Tue: 8:30am-11:30am, 12:30pm-4:30pm
Wed: 8:30am-11:30am, 12:30pm-4:30pm
Thu: 8:30am-11:30am, 12:30pm-4:30pm
Fri: 8:30am-11:30am, 12:30pm-4:30pm
Sat: Closed
Sun: Closed', -24.864205, 151.122572, 'North Burnett', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('44b56092-6519-573b-9d40-4acadfe51eca', 'Mount Perry Library', 'https://northburnett.qld.gov.au/libraries/', '66 Heussman Street, Mt Perry 4671', 'Mon: 10:00am-2:00pm
Tue: 10:00am-2:00pm
Wed: 10:00am-2:00pm
Thu: 10:00am-2:00pm
Fri: 10:00am-2:00pm
Sat: Closed
Sun: Closed', -25.175108, 151.64128, 'North Burnett', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('109fa31d-0625-5c0a-a5f4-b89a08720d8d', 'Mundubbera Library', 'https://northburnett.qld.gov.au/libraries/', '30 Lyons Street, Mundubbera 4626', 'Mon: 8:30am-11:30am, 12:30pm-4:30pm
Tue: 8:30am-11:30am, 12:30pm-4:30pm
Wed: 8:30am-11:30am, 12:30pm-4:30pm
Thu: 8:30am-11:30am, 12:30pm-4:30pm
Fri: 8:30am-11:30am, 12:30pm-4:30pm
Sat: Closed
Sun: Closed', -25.591663, 151.299152, 'North Burnett', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('eabf61be-3441-50e1-9e24-24bbfd71e4a3', 'Bamaga Indigenous Knowledge Centre', 'https://www.nparc.qld.gov.au/Our-services/Indigenous-knowledge-centres', 'Lot 79 Adidi Street, Bamaga 4876', 'Mon: 8am–1pm
Tue: 8am–1pm
Wed: 8am–1pm
Thu: 8am–1pm
Fri: 8am–1pm
Sat: Closed
Sun: Closed', -10.888163, 142.387946, 'Northern Peninsula Area', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('06f6f3d5-ad06-58ad-95cf-eb607a6bf0c2', 'Injinoo Indigenous Knowledge Centre', 'https://www.nparc.qld.gov.au/Our-services/Indigenous-knowledge-centres', '52 Bowie Street, Injinoo 4876', 'Mon: 8am–1pm
Tue: 8am–1pm
Wed: 8am–1pm
Thu: 8am–1pm
Fri: 8am–1pm
Sat: Closed
Sun: Closed', -10.907159, 142.321939, 'Northern Peninsula Area', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('4540533c-d6a9-5cf3-abd2-615c456a1548', 'New Mapoon Indigenous Knowledge Centre', 'https://www.nparc.qld.gov.au/Our-services/Indigenous-knowledge-centres', '80 Brown St, New Mapoon 4876', 'Mon: 8am–12 noon, 1– 5pm
Tue: 8am–12 noon, 1– 5pm
Wed: 8am–12 noon, 1– 5pm
Thu: 8am–12 noon, 1– 5pm
Fri: 8am–12:15pm
Sat: Closed
Sun: Closed', -10.869369, 142.384472, 'Northern Peninsula Area', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('cf07b4d5-f70b-5f12-b5f7-944f99e8d733', 'Seisia Indigenous Knowledge Centre', 'https://www.nparc.qld.gov.au/Our-services/Indigenous-knowledge-centres', 'Cr Tumema & Sunai St, Seisia 4876', 'Mon: 8am–12 noon, 1–5pm
Tue: 8am–12 noon, 1–5pm
Wed: 8am–12 noon, 1–5pm
Thu: 8am–12 noon, 1–5pm
Fri: 8am–12.15pm
Sat: Closed
Sun: Closed', -10.852937, 142.367052, 'Northern Peninsula Area', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('cd18501f-dc5b-5797-8d75-ff277f89b950', 'Umagico Indigenous Knowledge Centre', 'https://www.nparc.qld.gov.au/Our-services/Indigenous-knowledge-centres', '8 Charlie Street, Umagico 4876', 'Mon: 8am–12:30pm, 1:30– 5pm
Tue: 8am–12:30pm, 1:30– 5pm
Wed: 8am–12:30pm, 1:30– 5pm
Thu: 8am–12:30pm, 1:30– 5pm
Fri: 8am–12:15pm
Sat: Closed
Sun: Closed', -10.892354, 142.351399, 'Northern Peninsula Area', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('98e25412-72cf-58c8-9adf-090c298be7c8', 'Bwgcolman Indigenous Knowledge Center (Palm Island IKC)', 'https://www.palmcouncil.qld.gov.au/Services/Library', 'Lot 1 Main St, Palm Island 4816', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: Closed
Sun: Closed', -18.733938, 146.577464, 'Palm Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('2a180344-2ca9-539e-aa1a-6aedffaafa39', 'Cunnamulla Library', 'https://www.paroo.qld.gov.au/Community/Libraries', '16 John Street, Cunnamulla 4490', 'Mon: 9:00am-12:00pm, 1:00pm-4:30pm
Tue: 9:00am-12:00pm, 1:00pm-4:30pm
Wed: 10:00am-1:00pm, 2:00pm-4:30pm
Thu: 9:00am-12:00pm, 1:00pm-4:30pm
Fri: 9:00am-12:00pm, 1:00pm-4:30pm
Sat: Closed
Sun: Closed', -28.068726, 145.684454, 'Paroo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('07ee56fa-cc2e-5370-a3f4-dc33de63f515', 'Yowah Library', 'https://www.paroo.qld.gov.au/Community/Libraries', 'Yowah Rural Transaction centre, Yowah, Via Cunnamulla 4491', 'Mon: Closed
Tue: Closed
Wed: 9:00am-1:00pm
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -27.971229, 144.636275, 'Paroo', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('73cd2335-e208-587d-9ae3-07c03df8b2d1', 'Thaayorre-Munkan Library (Pormpuraaw IKC)', 'https://www.pormpuraaw.qld.gov.au/community-info-services/community-services-facilities/', 'Thaayorre-Munkan Library, Pormpuraaw 4892', 'Mon: 11:00am - 4:00pm
Tue: 11:00am - 4:00pm
Wed: 11:00am - 4:00pm
Thu: 11:00am - 4:00pm
Fri: 11:00am - 4:00pm
Sat: Closed
Sun: Closed', -14.899197, 141.620116, 'Pormpuraaw', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('54d258c1-754d-50c7-9933-ab6cd4f04aa2', 'Quilpie Library', 'https://quilpie.qld.gov.au/community-facilities/quilpie-shire-library/', '52 Brolga Street, Quilpie 4480', 'Mon: 10:00am-1:00pm, 2:00pm-4:30pm
Tue: 10:00am-1:00pm, 2:00pm-4:30pm
Wed: 10:00am-1:00pm, 2:00pm-4:30pm
Thu: 10:00am-1:00pm, 2:00pm-4:30pm
Fri: 10:00am-1:00pm, 2:00pm-4:30pm
Sat: Closed
Sun: Closed', -26.613829, 144.266255, 'Quilpie', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('b5d4c095-d971-5787-9fc9-cc4ed7611ad4', 'Richmond Library', 'https://www.richmond.qld.gov.au/services/library', '52 Goldring Street, Richmond 4822', 'Mon: 12:00 noon-4:00pm
Tue: 12:00 noon-4:00pm
Wed: 9:00am-1:00pm
Thu: 12:00 noon-4:00pm
Fri: 12:00 noon-4:00pm
Sat: 9:00am-12:00 noon (April to September only)
Sun: Closed', -20.73169, 143.143162, 'Richmond', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('61a64c81-d4b1-56e4-9c39-6f599c1e3f69', 'Gracemere Library', 'https://www.rockhamptonregion.qld.gov.au/FacilitiesRecreation/Library/Library-Hours', '1 Ranger Street, Gracemere 4702', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: Closed
Sat: 9:00am-12:00 noon (alternating)
Sun: Closed', -23.43996, 150.457512, 'Rockhampton', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9a428d5e-67de-509b-9aa6-d2eeeecbe0ff', 'Mount Morgan Library', 'https://www.rockhamptonregion.qld.gov.au/FacilitiesRecreation/Library/Library-Hours', '31 Morgan Street, Mount Morgan 4714', 'Mon: 9:00am-1:00pm, 2:00pm-5:00pm
Tue: Closed
Wed: 9:00am-1:00pm, 2:00pm-5:00pm
Thu: Closed
Fri: 9:00am-1:00pm, 2:00pm-5:00pm
Sat: 9:00am-12noon (alternating)
Sun: Closed', -23.645124, 150.386567, 'Rockhampton', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('afb36bff-e492-56e1-a04e-b634305613cd', 'Rockhampton Northside Library', 'https://www.rockhamptonregion.qld.gov.au/FacilitiesRecreation/Library/Library-Hours', '154 Berserker Street, North Rockhampton 4701', 'Mon: Closed
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: 9:00am-5:30pm
Sat: 9:00am-12:00 noon
Sun: Closed', -23.364701, 150.529701, 'Rockhampton', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('6823102e-776e-5a0a-8b6b-7072612da5ff', 'Rockhampton Southside Library', 'https://www.rockhamptonregion.qld.gov.au/FacilitiesRecreation/Library/Library-Hours', '230 Bolsover Street, Rockhampton 4700', 'Mon: 9:00am-5:30pm
Tue: 9:00am-5:30pm
Wed: 9:00am-5:30pm
Thu: 9:00am-5:30pm
Fri: 9:00am-5:30pm
Sat: 9:00am-3:00pm
Sun: Closed', -23.381549, 150.51346, 'Rockhampton', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('7bbdd601-2111-509b-bbb6-2e1c2cce00be', 'Blackbutt Library', 'https://www.southburnett.qld.gov.au/Places-and-spaces/Facilities/Libraries/Locations-and-hours', '69 Hart Street, Blackbutt 4314', 'Mon: 8.30am-4.30pm
Tue: 8.30am-4.30pm
Wed: 8.30am-4.30pm
Thu: 8.30am-4.30pm
Fri: 8.30am-4.30pm
Sat: Closed
Sun: Closed', -26.884383, 152.101593, 'South Burnett', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('e39273f6-7e76-5ebc-b209-189b7af4a9c7', 'Kingaroy Library', 'https://www.southburnett.qld.gov.au/Places-and-spaces/Facilities/Libraries/Locations-and-hours', 'Civic Centre, Kingaroy 4610', 'Mon: 8:30am-5:00pm
Tue: 8:30am-5:00pm
Wed: 8:30am-4:00pm
Thu: 8:30am-5:00pm
Fri: 8:30am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.54022, 151.837626, 'South Burnett', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('bfe4aa0e-a4b0-5752-b40a-64287f055b72', 'Murgon Library', 'https://www.southburnett.qld.gov.au/Places-and-spaces/Facilities/Libraries/Locations-and-hours', '42 Stephens Street, Murgon 4605', 'Mon: 8.30am-4.30pm
Tue: 8.30am-4.30pm
Wed: 8.30am-4.30pm
Thu: 8.30am-4.30pm
Fri: 8.30am-4.30pm
Sat: Closed
Sun: Closed', -26.24067, 151.94216, 'South Burnett', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('8f56c060-4e56-5438-9ac2-0ab954e5d9de', 'Nanango Library', 'https://www.southburnett.qld.gov.au/Places-and-spaces/Facilities/Libraries/Locations-and-hours', '48 Drayton Street, Nanango 4615', 'Mon: 8.30am-4.30pm
Tue: 8.30am-4.30pm
Wed: 8.30am-4.00pm
Thu: 8.30am-4.30pm
Fri: 8.30am-4.30pm
Sat: Closed
Sun: Closed', -26.670682, 152.002265, 'South Burnett', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('bd221b7b-f5f6-55d0-bbbf-d874a39392e2', 'Proston Library', 'https://www.southburnett.qld.gov.au/Places-and-spaces/Facilities/Libraries/Locations-and-hours', '34 Blake Street, Proston 4613', 'Mon: Closed
Tue: 9.30am-1:00pm, 2:00pm-4.30pm
Wed: 9.30am-1:00pm, 2:00pm-4.00pm
Thu: 9.30am-1:00pm, 2:00pm-4.30pm
Fri: 9.30am-1:00pm
Sat: Closed
Sun: Closed', -26.16352, 151.601307, 'South Burnett', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('c45d713e-a762-52ef-8f9c-f9876d990f64', 'Wondai Library', 'https://www.southburnett.qld.gov.au/Places-and-spaces/Facilities/Libraries/Locations-and-hours', 'Mackenzie Street, Wondai 4606', 'Mon: 8.30am-4.30pm
Tue: 8.30am-4.30pm
Wed: 8.30am-4.30pm
Thu: 8.30am-4.30pm
Fri: 8.30am-4.30pm
Sat: Closed
Sun: Closed', -26.319027, 151.873257, 'South Burnett', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('371cb10b-4cac-5c32-9da3-f5b8f2121cc7', 'Allora Library', 'https://www.sdrc.qld.gov.au/living-here/community-directory/listings/council-services-facilities/allora-library', '78 Herbert Street, Allora 4362', 'Mon: 1:00pm-4:30pm
Tue: 1:00pm-4:30pm
Wed: 9:30am - 12pm, 1pm - 4:30pm
Thu: 1:00pm-4:30pm
Fri: 1:00pm-4:30pm
Sat: Closed
Sun: Closed', -28.033484, 151.982891, 'Southern Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('f6b12aef-4cff-5561-9d27-e88af94a06ae', 'Stanthorpe Library', 'https://www.sdrc.qld.gov.au/living-here/community-directory/listings/council-services-facilities/stanthorpe-library', '56 Lock Street, Stanthorpe 4380', 'Mon: 10:00am-5:00pm
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-6:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -28.654121, 151.932488, 'Southern Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('b65ecfa3-0427-5b0e-924e-3acc1307ad01', 'Warwick Library', 'https://www.sdrc.qld.gov.au/living-here/community-directory/listings/council-services-facilities/warwick-library', '49 Albion Street, Warwick 4370', 'Mon: 10:00am-5:30pm
Tue: 10:00am-5:30pm
Wed: 10:00am-5:30pm
Thu: 9:30am-5:30pm
Fri: 9:30am-5:30pm
Sat: 9:00am-12:00 noon
Sun: Closed', -28.215215, 152.03468, 'Southern Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('86eb96ee-0160-53ce-a29b-4a1214c09e7f', 'Atherton Library', 'https://www.trc.qld.gov.au/services-and-facilities/libraries/find-a-library/', '16 Robert Street, Atherton 4883', 'Mon: 10:00am-5:00pm
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.268905, 145.478854, 'Tablelands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('3995b271-8c3f-5e76-98c7-9cdb438b56ed', 'Herberton Library & Customer Service Centre', 'https://www.trc.qld.gov.au/services-and-facilities/libraries/find-a-library/', '61 Grace Street, Herberton 4883', 'Mon: Closed
Tue: 10:00am-2:00pm
Wed: 2:00pm-5:00pm
Thu: 10:00am-2:00pm
Fri: 2:00pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.384152, 145.385812, 'Tablelands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9e860ac8-3b36-53b6-9816-ef671ff2922d', 'Malanda Library & Customer Service Centre', 'https://www.trc.qld.gov.au/services-and-facilities/libraries/find-a-library/', '31 James Street, Malanda 4885', 'Mon: Closed
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.352768, 145.59435, 'Tablelands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('da355d33-2eb0-5294-9f72-89aeca78244e', 'Millaa Millaa Library', 'https://www.trc.qld.gov.au/services-and-facilities/libraries/find-a-library/', '10 Main Street, Millaa Millaa 4886', 'Mon: Closed
Tue: 2:00pm-5:00pm
Wed: Closed
Thu: Closed
Fri: 10:00am-2:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.511937, 145.613716, 'Tablelands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('55e92cd7-127d-5805-a5ad-bf6c7505fa6d', 'Mt Garnet Library', 'https://www.trc.qld.gov.au/services-and-facilities/libraries/find-a-library/', '22 Opal Street, Mount Garnet 4872', 'Mon: Closed
Tue: 10:00am-1:00pm
Wed: Closed
Thu: 2:00pm-5:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -17.676199, 145.116343, 'Tablelands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('b881252e-9309-5f35-a1db-cd18513ec08a', 'Ravenshoe Library & Customer Service Centre', 'https://www.trc.qld.gov.au/services-and-facilities/libraries/find-a-library/', '24 Moore Street, Ravenshoe 4888', 'Mon: Closed
Tue: 10:00am-5:00pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: 10:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.61088, 145.488263, 'Tablelands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('1c8aa029-399a-56e0-80dd-7a4441bbce68', 'Yungaburra Library', 'https://www.trc.qld.gov.au/services-and-facilities/libraries/find-a-library/', 'Maud Kehoe Park, Yungaburra 4872', 'Mon: Closed
Tue: 10:00am-2:00pm
Wed: Closed
Thu: Closed
Fri: 2:00pm-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -17.2707, 145.583342, 'Tablelands', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('54093d45-0593-533c-a1f6-abb53eab5980', 'Cecil Plains Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours', 'Taylor Street, Cecil Plains 4407', 'Mon: Closed
Tue: Closed
Wed: 10:00am-1:00pm, 2:00pm-5:00pm
Thu: Closed
Fri: 10:00am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -27.532982, 151.194436, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('0f5be3f3-95d8-590c-a9ab-be96770d7182', 'Clifton Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours/Clifton-Library', 'Meara Place, Clifton 4361', 'Mon: Closed
Tue: 9:30am-1:00pm, 2:00pm-5:00pm
Wed: 9:30am-1:00pm, 2:00pm-5:00pm
Thu: 9:30am-1:00pm, 2:00pm-5:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -27.928768, 151.905416, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('2e76d93f-2d9d-5564-8888-ff564d94821a', 'Goombungee Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours/Goombungee-Library', '89 Mocatta Street, Goombungee 4354', 'Mon: Closed
Tue: 9:30am-1:00pm, 2:00pm-5:00pm
Wed: 9:30am-1:00pm, 2:00pm-5:00pm
Thu: 9:30am-1:00pm, 2:00pm-5:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -27.303814, 151.851686, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('047090a5-870b-5ca1-92d4-0776213c78f3', 'Highfields Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours/Highfields-Library', '32 O’Brien Road, Highfields 4352', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-6:00pm
Fri: 9:00am-5:00pm
Sat: 10:00am-2:00pm
Sun: Closed', -27.450033, 151.946765, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('84019507-88d9-55c8-ad7f-e0d88f28430a', 'John French VC Memorial Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours/Crows-Nest-Library-John-French-VC-Memorial-Library', 'Cnr New England Highway and William Street, Crows Nest 4355', 'Mon: 9:00am-1:00pm, 2:00pm-5:00pm
Tue: Closed
Wed: 9:00am-1:00pm, 2:00pm-5:00pm
Thu: 2:00pm-5:00pm
Fri: 9:00am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -27.261163, 152.054381, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('e63b00ba-16aa-57b4-91e0-abba17a779fd', 'Millmerran Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours', '2-16 Campbell Street, Millmerran 4357', 'Mon: Closed
Tue: 10:00am-1:00pm, 2:00pm-5:00pm
Wed: Closed
Thu: 10:00am-1:00pm, 2:00pm-5:00pm
Fri: 10:00am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -27.875837, 151.270489, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('fdb65736-5342-5c8e-beb9-026ca0f7567d', 'Oakey Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours', '60 Campbell Street, Oakey 4401', 'Mon: 9:00am-1:00pm, 2:00pm-5:00pm
Tue: 9:00am-1:00pm, 2:00pm-5:00pm
Wed: 9:00am-1:00pm, 2:00pm-5:00pm
Thu: 9:00am-1:00pm, 2:00pm-5:00pm
Fri: 9:00am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -27.435432, 151.721787, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('46329071-2eea-5c64-8b7d-231c694655bf', 'Pittsworth Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours/Pittsworth-Library', 'Olympia Arcade, Pittsworth 4356', 'Mon: Closed
Tue: 9:30am-1:00pm, 2:00pm-5:00pm
Wed: 9:30am-1:00pm, 2:00pm-5:00pm
Thu: 9:30am-1:00pm, 2:00pm-5:00pm
Fri: 9:30am-1:00pm, 2:00pm-5:00pm
Sat: Closed
Sun: Closed', -27.715925, 151.633022, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('52daf4c5-4f13-52e2-8284-c98c75c3a7fa', 'Quinalow Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours', 'Daly Street, Quinalow 4403', 'Mon: Closed
Tue: 9:00am-1:00pm
Wed: 2:00pm-4:00pm
Thu: Closed
Fri: Closed
Sat: Closed
Sun: Closed', -27.111768, 151.62446, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('a3f8c0b3-2fe9-5db0-803a-9bcef3651993', 'Toowoomba City Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours/Toowoomba-City-Library', '155 Herries Street, Toowoomba 4350', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-7:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 10:00am-2:30pm
Sun: Closed', -27.56444, 151.949814, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('c044b2f4-e991-5458-97b5-8d3ec138f29c', 'Yarraman Library', 'https://www.tr.qld.gov.au/Places-and-activities/Libraries/Library-locations-and-opening-hours/Yarraman-Library', 'Toomey Street, Yarraman 4614', 'Mon: Closed
Tue: 10:00am-1:00pm, 2:00pm-5:00pm
Wed: 10:00am-1:00pm
Thu: 10:00am-1:00pm, 2:00pm-5:00pm
Fri: Closed
Sat: Closed
Sun: Closed', -26.840695, 151.98062, 'Toowoomba', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('af01714c-b2e8-5e1c-9ef0-9910386195be', 'Ngulaig Meta (Torres Shire RLQ)', 'https://www.torres.qld.gov.au/Community/Council-Facilities/Thursday-Island/Library', 'Ken Brown Oval, Thursday Island 4875', 'Mon: 9:00am-12:00pm, 3:00pm-5:00pm
Tue: 9:00am-12:00pm, 3:00pm-5:00pm
Wed: 9:00am-12:00pm, 3:00pm-5:00pm
Thu: 9:00am-12:00pm, 3:00pm-5:00pm
Fri: 9:00am-12:00pm, 3:00pm-5:00pm
Sat: Closed
Sun: Closed', -10.586798, 142.213131, 'Torres', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('ce1d0118-6966-55d5-ba83-f265f27d4b9a', 'Badu Indigenous Knowledge Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 201 Nona Street, Badu Island 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -10.15877, 142.166781, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('478ee2cd-a0ac-5319-a095-f7ab84588b3b', 'Boigu Indigenous Knowledge Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 66 Chambers Street, Boigu Island 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -9.231164, 142.220791, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('d6526d38-ac66-5bc2-96a1-deb6cb171a09', 'Dauan Indigenous Knowledge Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 84 Main Street, Dauan Island 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -9.412442, 142.539134, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('e2656d10-da1e-5f4f-a1d0-0e77791db817', 'Erub Indigenous Knowledge Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 84 Medige Village, Erub Island 4875', 'Mon: Closed
Tue: 11am–12 noon, 1–5pm
Wed: 11am–12 noon, 1–5pm
Thu: 11am–12 noon, 1–5pm
Fri: Closed
Sat: Closed
Sun: Closed', -9.596867, 143.761188, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('8a2c2820-f75f-5021-b5cf-ca21c2b1afaf', 'Hammond Island Indigenous Knowledge Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 12 Francis Road, Kirirri (Hammond Is.) 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -10.554943, 142.217726, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('a96beb5d-bf4c-54e8-90de-701844c31a49', 'Iama Dawita Cultural Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 20 Mosby Street, Yam Island 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -9.899556, 142.767738, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('0b1090d3-3239-5dd4-8afc-0f8694e3ba8d', 'Kubin Indigenous Knowledge Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 143 Ikilgau Yabu, Kubin 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -10.234985, 142.217056, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('e601f8c2-52e8-5709-b5ef-518a403b1905', 'Mabuiag Ngalpun Ngulaygaw Lag Resource Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 40 Map Street, Mabuiag Island 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -9.952967, 142.192679, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('d63ff22e-c2af-5598-8dab-e13781b9c68a', 'Poruma Ngalpun Ngulaygaw Lag', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 56 Mimia Street, Poruma Island 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -10.050243, 143.06387, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('2cbc2e4a-92b3-58bd-9ccf-5f93801a182a', 'Warraber Indigenous Knowledge Centre', 'https://tsirc.qld.gov.au/our-work/arts-and-culture/indigenous-knowledge-centres/', 'Lot 52 Ganaia Street, Warraber Island 4875', 'Mon: 10am–12 noon, 1–4pm
Tue: 10am–12 noon, 1–4pm
Wed: 10am–12 noon, 1–4pm
Thu: 10am–12 noon, 1–4pm
Fri: Closed
Sat: Closed
Sun: Closed', -10.20494, 142.826431, 'Torres Strait Island', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('b79cbb1e-3a83-529e-bba1-2c7f276a90ff', 'Aitkenvale', 'https://www.townsville.qld.gov.au/facilities-and-recreation/libraries/library-locations/citylibraries-aitkenvale', '4 Petunia Street, Aitkenvale 4814', 'Mon: 9:00am-6:00pm
Tue: 9:00am-8:00pm
Wed: 9:00am-8:00pm
Thu: 9:00am-6:00pm
Fri: 9:00am-6:00pm
Sat: 9:00am-3:00pm
Sun: 9:00am-1:00pm', -19.295081, 146.771859, 'Townsville', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9fcfe721-dab1-5a54-b68c-94ea972cc39e', 'Flinders Street Library', 'https://www.townsville.qld.gov.au/facilities-and-recreation/libraries/library-locations/citylibraries-flinders-street', 'Level 1, Northtown, Townsville 4810', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: 9:00am-1:00pm', -19.258722, 146.817931, 'Townsville', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('115514c4-1e79-5b01-8686-a2e3801cf89e', 'Riverway Library', 'https://www.townsville.qld.gov.au/facilities-and-recreation/libraries/library-locations/citylibraries-riverway', '20 Village Blvd, Thuringowa Central 4817', 'Mon: 9:00am-6:00pm
Tue: 9:00am-6:00pm
Wed: 9:00am-6:00pm
Thu: 9:00am-8:00pm
Fri: 9:00am-6:00pm
Sat: 8:00am-3:00pm
Sun: 9:00am-1:00pm', -19.31982, 146.73059, 'Townsville', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('2166d3f1-e0c0-52e4-8d5b-dd3218b79ec9', 'Hibberd Library', 'https://www.weipatownauthority.com.au/hibberd-library', 'Hibberd Drive, Weipa 4874', 'Mon: 9:00am-4:30pm
Tue: 9:00am-4:30pm
Wed: 9:00am-4:30pm
Thu: 9:00am-4:30pm
Fri: 9:00am-4:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -12.621981, 141.877932, 'Weipa', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('43b5b3d1-b818-5974-876e-a5b82545d5e6', 'Bell Library', 'https://www.westerndownslibraries.com/locations/', 'Bell Bunya Community Centre, Bell 4408', 'Mon: 9:00am-2:00pm
Tue: 9:00am-2:00pm
Wed: 9:00am-4:30pm
Thu: 9:00am-2:00pm
Fri: 9:00am-2:00pm
Sat: Closed
Sun: Closed', -26.929516, 151.447817, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('b340deb3-305f-5f24-9fd4-0ca13feb84a8', 'Chinchilla Library', 'https://www.westerndownslibraries.com/locations/', '80/86 Heeney St, Chinchilla 4413', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.740513, 150.624879, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('ceb6edb3-f7dd-5fcf-bace-9d6c7ca99655', 'Dalby Library', 'https://www.westerndownslibraries.com/locations/', 'Level 1, Dalby 4405', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -27.184517, 151.264777, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('4ca44371-87a8-5420-a966-394506303031', 'Jandowae Library', 'https://www.westerndownslibraries.com/locations/', '22 George Street, Jandowae 4410', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: Closed
Sun: Closed', -26.78142, 151.110621, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('7260c198-5d93-5618-8b90-50a6717d0e8f', 'Meandarra Library', 'https://www.westerndownslibraries.com/locations/', 'Sara Street, Meandarra 4422', 'Mon: 10:00am-12:30pm, 1:00pm-4:00pm
Tue: 10:00am-12:30pm, 1:00pm-4:00pm
Wed: 10:00am-12:30pm, 1:00pm-4:00pm
Thu: 10:00am-12:30pm, 1:00pm-4:00pm
Fri: 10:00am-12:30pm, 1:00pm-4:00pm
Sat: Closed
Sun: Closed', -27.322586, 149.882685, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('13c73d27-e33e-5d09-ab21-7ace6d257bb7', 'Miles Library', 'https://www.westerndownslibraries.com/locations/', 'Corner Dawson and Murilla Streets, Miles 4415', 'Mon: 9:00am-5:00pm
Tue: 9:00am-5:00pm
Wed: 9:00am-5:00pm
Thu: 9:00am-5:00pm
Fri: 9:00am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed', -26.659179, 150.186346, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('1dfa633e-4fd5-510c-be78-3dcd4435ecb7', 'Moonie Library', 'https://www.westerndownslibraries.com/locations/', 'Leichhardt Highway, Moonie 4406', 'Mon: 9:00am-3:00pm
Tue: 9:00am-3:00pm
Wed: 9:00am-3:00pm
Thu: 9:00am-3:00pm
Fri: 9:00am-3:00pm
Sat: Closed
Sun: Closed', -27.717105, 150.371128, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('9801589f-f27c-59f0-ad31-da0f4f57d59d', 'Tara Library', 'https://www.westerndownslibraries.com/tara-library/', '31 Day Street, Tara 4421', 'Mon: 9:30am-12:30pm, 1:30pm-5:00pm
Tue: 9:30am-12:30pm, 1:30pm-5:00pm
Wed: 9:30am-12:30pm, 1:30pm-5:00pm
Thu: 9:30am-12:30pm, 1:30pm-5:00pm
Fri: 9:30am-12:30pm, 1:30pm-5:00pm
Sat: Closed
Sun: Closed', -27.276845, 150.459073, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('d2b55dfc-6d33-58c2-8d24-1c0747b15328', 'Wandoan Library', 'https://www.westerndownslibraries.com/locations/', '6 Henderson Road, Wandoan 4419', 'Mon: 9:00am-12:00 noon, 1:15pm-5:00pm
Tue: 9:00am-12:00 noon, 1:15pm-5:00pm
Wed: 9:00am-12:00 noon, 1:15pm-5:00pm
Thu: 9:00am-12:00 noon, 1:15pm-5:00pm
Fri: 9:00am-12:00 noon, 1:15pm-5:00pm
Sat: Closed
Sun: Closed', -26.121038, 149.958758, 'Western Downs', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('2c708168-ed64-5450-9d65-82a0f37e2b40', 'Bowen Library', 'https://www.whitsundayrc.qld.gov.au/Community-and-Environment/Facilities-and-Recreation/Libraries/Using-Your-Library', '67 Herbert Street, Bowen 4805', 'Mon: 8:15am-4:45pm
Tue: 8:15am-4:45pm
Wed: 8:15am-4:45pm
Thu: 8:15am-4:45pm
Fri: 8:15am-4:45pm
Sat: 8:45am-11.45am
Sun: Closed', -20.011875, 148.245594, 'Whitsunday', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('a8609209-45d8-5bbc-ab49-03dfcde85730', 'Cannonvale Library', 'https://www.whitsundayrc.qld.gov.au/Community-and-Environment/Facilities-and-Recreation/Libraries/Using-Your-Library', 'Shop C1, Whitsunday Plaza, Cannonvale 4802', 'Mon: 9:30am-4:30pm
Tue: 9:30am-4:30pm
Wed: 9:30am-4:30pm
Thu: 9:30am-4:30pm
Fri: 9:30am-4:30pm
Sat: 10:00am-1:00pm
Sun: Closed', -20.289959, 148.676318, 'Whitsunday', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('175acfc8-97b5-59d4-a6da-889f90638cae', 'Collinsville Library', 'https://www.whitsundayrc.qld.gov.au/Community-and-Environment/Facilities-and-Recreation/Libraries/Using-Your-Library', '37 Conway Street, Collinsville 4804', 'Mon: 8:15am-4:45pm
Tue: 8:15am-4:45pm
Wed: 8:15am-4:45pm
Thu: 8:15am-4:45pm
Fri: 8:15am-4:45pm
Sat: Closed
Sun: Closed', -20.552978, 147.845408, 'Whitsunday', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('4d449a81-8405-51fe-a53e-d89b31034300', 'Proserpine Library', 'https://www.whitsundayrc.qld.gov.au/Community-and-Environment/Facilities-and-Recreation/Libraries/Using-Your-Library', '12 Main Street, Proserpine 4800', 'Mon: 8:15am-4:45pm
Tue: 8:15am-4:45pm
Wed: 8:15am-4:45pm
Thu: 8:15am-4:45pm
Fri: 8:15am-4:45pm
Sat: 8:45am-11:45am
Sun: Closed', -20.401719, 148.580217, 'Whitsunday', 'Independent Library Service', 'State Library of Queensland, CC BY 4.0'),
  ('84773229-dbcc-5166-9ab5-baacf21fea8e', 'Winton Library', 'https://www.winton.qld.gov.au/services/library-services', '76 Elderslie Street, Winton 4735', 'Mon: 9:30am-4:30pm
Tue: 9:30am-4:30pm
Wed: 9:30am-4:30pm
Thu: 9:30am-4:30pm
Fri: 9:30am-4:30pm
Sat: 9:30am-11:30am
Sun: Closed', -22.390169, 143.037354, 'Winton', 'Rural Libraries Queensland', 'State Library of Queensland, CC BY 4.0'),
  ('804dcae8-a532-58ae-a0f0-815cbbd70e42', 'Woorabinda Indigenous Knowledge Centre', 'https://www.woorabinda.qld.gov.au/community-services/community-services', '122 Carbine Street, Woorabinda 4713', 'Mon: 8:30am-5:00pm
Tue: 8:30am-5:00pm
Wed: 8:30am-5:00pm
Thu: 8:30am-5:00pm
Fri: 8:30am-12:00 noon
Sat: Closed
Sun: Closed', -24.13366, 149.457266, 'Woorabinda', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('2c0dc463-7994-5d38-ab0c-7ebc2d009c00', 'Binal Mungka Bayan Knowledge Centre (Wujal Wujal IKC)', 'https://wujalwujalcouncil.qld.gov.au/community/indigenous-knowledge-centre/', 'Hartwig Street, Wujal Wujal 4895', 'Mon: 9am-2:30pm
Tue: 9am-2:30pm
Wed: 9am-2:30pm
Thu: 9am-2:30pm
Fri: Closed
Sat: Closed
Sun: Closed', -15.944629, 145.318331, 'Wujal Wujal', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0'),
  ('71e3f871-35ae-5854-8843-4cefd7fe9bc7', 'Yarrabah Knowledge Centre', NULL, 'Lot 207 Noble Drive, Yarrabah 4871', 'Mon: 8:00am-4:45pm
Tue: 8:00am-4:45pm
Wed: 8:00am-4:45pm
Thu: 8:00am-4:45pm
Fri: 8:00am-12:15pm
Sat: Closed
Sun: Closed', -16.907672, 145.866809, 'Yarrabah', 'Indigenous Knowledge Centre', 'State Library of Queensland, CC BY 4.0')
) AS v (id, name, website, address, open, latitude, longitude, council, type, source)
WHERE NOT EXISTS (SELECT 1 FROM public.libraries l WHERE l.id::text = v.id);

COMMIT;
NOTIFY pgrst, 'reload schema';
