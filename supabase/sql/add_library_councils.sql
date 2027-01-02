-- Fills in the council for the 149 libraries that didn't have one, for the library council filter.
-- Also adds opening hours for 6 Queensland libraries that had none.
-- Hours: State Library of Queensland, public libraries directory 2026 (CC BY 4.0).
-- Only empty values are filled in. Safe to run more than once.

BEGIN;

UPDATE public.libraries l SET council = v.council
FROM (VALUES
  ('d1fab80f-c4dd-4ec9-a669-5ca12a1a80dd', 'Brisbane'),
  ('246cdaa1-db18-4b37-bf32-46a37943a8b5', 'Brisbane'),
  ('1e63e408-2074-4313-8a57-53532d0bd2eb', 'Brisbane'),
  ('7d522153-fe50-4568-8592-5ba5320581cd', 'Brisbane'),
  ('62324d69-62f9-4885-8991-fa6b7ef0d83e', 'Brisbane'),
  ('491bf5fa-49bd-473a-9fa1-0013cf5280ce', 'Brisbane'),
  ('2e3da3d2-f638-4c13-b2d2-d16cb6cb8f7b', 'Brisbane'),
  ('6dab9c24-5e92-4fb7-bb1a-b34a06dc9d5b', 'Brisbane'),
  ('a6fd2f66-6485-4c8d-abaa-dc9f8105b6b1', 'Brisbane'),
  ('86fd3ece-12f4-4b80-95b0-cb7ef86059a0', 'Brisbane'),
  ('8ea2b02d-a688-4983-9218-253b1732718e', 'Brisbane'),
  ('ba609bf3-7795-4fc9-8487-868067afe252', 'Brisbane'),
  ('ea0d6112-aa05-4b2e-b54c-1e31f499a200', 'Brisbane'),
  ('624e9e95-714f-475d-91fd-6b915f4f095a', 'Brisbane'),
  ('e1000fc6-2e03-43de-8895-1cfed35edf04', 'Brisbane'),
  ('c99338f7-d42d-419c-a92f-e948c3e750ea', 'Brisbane'),
  ('c24ebbf1-92b0-42e6-9f85-1ced6a369434', 'Brisbane'),
  ('51001033-184b-41f0-8c85-13e1740c57ca', 'Brisbane'),
  ('1f0748f7-c866-4291-9c1d-acf62385516f', 'Brisbane'),
  ('6c454635-392a-4b0a-a394-eb1b217d6702', 'Brisbane'),
  ('39bf962d-673d-4aba-b4ae-b6173326cff7', 'Brisbane'),
  ('98882161-1bd9-4b47-9293-843315823473', 'Brisbane'),
  ('831dddb8-0798-4e4f-bcf0-7488f2015241', 'Brisbane'),
  ('167923ff-edba-4d64-a38a-cd830909bb92', 'Brisbane'),
  ('3b198edb-daba-4d86-8210-8406b7de8691', 'Brisbane'),
  ('0e2e8eac-9fd1-4cba-9a06-c035ec8c8c66', 'Brisbane'),
  ('f8c12ad6-14c5-446f-a216-f87ce2d4b961', 'Brisbane'),
  ('ee96175f-6b07-470e-b976-7d6d556f56d6', 'Brisbane'),
  ('dc027ac4-9eae-426e-bae1-9180bd3c3d94', 'Brisbane'),
  ('c857ca20-d264-4dc5-84f0-8f2117ef1163', 'Brisbane'),
  ('fe43b83b-d4d3-4c8b-84f4-fa9f8ec1eb01', 'Brisbane'),
  ('6748a169-6679-4dfd-8ec7-86bcab0cb042', 'Brisbane'),
  ('15005ae8-946a-4a9e-8749-f9ca2a8086ad', 'Brisbane'),
  ('651284b5-676f-4f9f-8ec2-37d516abe4c6', 'Brisbane'),
  ('98279de0-acc8-4f4f-8ee7-402357ca0a0a', 'Brisbane'),
  ('837c7a91-07a1-4409-8997-3662f6bcc3a9', 'Brisbane'),
  ('05a781c4-e6a7-48f3-a5cf-7367622f6a4a', 'Cessnock'),
  ('fb372598-cccd-41b4-86ce-6c202af84aa1', 'Cessnock'),
  ('23eea7c7-742a-4427-9ede-f7aa16e92ab8', 'Dungog'),
  ('33c5e6a7-7948-442f-b30d-7d10ef0ec7a1', 'Gold Coast'),
  ('32a78b45-3659-4a9b-9263-21d9087aa037', 'Gold Coast'),
  ('0cc35c16-329b-4da9-a8de-f56efe23926c', 'Gold Coast'),
  ('02abecf9-2f20-4e89-aa2b-ca520ad43b1b', 'Gold Coast'),
  ('c566fd5a-4945-4b9d-90df-8a5b1c504afa', 'Gold Coast'),
  ('b70c4bb8-ce35-4329-bb34-6fbc9242d041', 'Gold Coast'),
  ('a2c47271-39f5-464a-9a67-1affa3807ca4', 'Gold Coast'),
  ('80208cd6-6d89-4a9c-be10-bfaab68f8861', 'Gold Coast'),
  ('4f31c78f-e415-4e73-83c8-fe8f721a58e3', 'Gold Coast'),
  ('6752d06f-335c-4c15-908a-49b6c2353aa4', 'Gold Coast'),
  ('03362365-3f67-4b6e-ba8d-e571489bcb40', 'Gold Coast'),
  ('f97eaddd-ce4a-4b13-b5c9-1f7ed1986e98', 'Gold Coast'),
  ('7680daa5-a7dd-458c-b335-838513860540', 'Ipswich'),
  ('574d0188-6188-4918-b567-a1a09e6d827a', 'Ipswich'),
  ('b6e14cc9-b9d4-44ed-a5dc-6b5a22ac57a1', 'Ipswich'),
  ('591cb32f-3f10-4e75-b635-c6c83b25d8e2', 'Ipswich'),
  ('b8a55da7-ecff-4dca-82e2-8cddbe6da8e4', 'Ipswich'),
  ('e0074226-553c-4ecc-bcd0-1bd3b17a1887', 'Ipswich'),
  ('dfaf5edb-8ba0-433e-bb93-f1aac28b97ff', 'Lake Macquarie'),
  ('10da573c-46d1-4797-92fa-aaf711e54e5f', 'Lake Macquarie'),
  ('cd90eb1b-57e4-4b5e-985c-69438a47560d', 'Lake Macquarie'),
  ('40ca58dd-e5e9-49dd-9c3a-554ff9e10252', 'Lake Macquarie'),
  ('5081f2bc-85fe-449a-b11a-e6e5ef282069', 'Lake Macquarie'),
  ('a5122380-832b-47bd-b744-84482214eeeb', 'Lake Macquarie'),
  ('a5ca0aec-e450-414f-bbe3-91a3472e8bca', 'Lake Macquarie'),
  ('afce90ba-c19a-43fd-9576-e93098dd5484', 'Lake Macquarie'),
  ('8daa8eec-e36c-4d8d-af80-9ba236741a5d', 'Lake Macquarie'),
  ('3c17948a-bade-4093-8eb6-ab2968a42a87', 'Lake Macquarie'),
  ('e7df1ffa-56b3-4821-9e11-c50003fed800', 'Lake Macquarie'),
  ('5b1ad854-310f-4846-b6c4-6db9f23df412', 'Lockyer Valley'),
  ('413c7d0d-263b-42c1-9ba2-088d2a2cdd14', 'Lockyer Valley'),
  ('11a7e50a-6b31-46ee-967c-c5debe9e3070', 'Logan'),
  ('9863b56c-806d-48be-aec1-d533197dcce2', 'Logan'),
  ('7e5906dc-0bfe-4139-9451-1313eb193b72', 'Logan'),
  ('39455b69-6fd0-4b56-a3ac-b7e019dca62a', 'Logan'),
  ('8b60fa14-3b33-4bd9-887a-090dc53bde8b', 'Logan'),
  ('50d6ce95-1c24-4752-8cb5-f07c698d5e98', 'Logan'),
  ('a2b76082-173c-44d7-8dd8-8b80952d9983', 'Logan'),
  ('5e92df7f-4a9f-4a55-94bd-690a251c76fd', 'Logan'),
  ('e17c8132-8355-4c6d-994e-f17dc87759c6', 'Logan'),
  ('470385e0-1294-40f6-aa76-5223017d6751', 'Maitland'),
  ('a1bf8b75-b55a-47f2-a8a1-93734e06deed', 'Maitland'),
  ('32bf9a91-1ed0-42f1-84e4-8a251b4953c3', 'Maitland'),
  ('1b33b2d5-042f-4f6b-9d2c-9bd099934143', 'Maitland'),
  ('5db457f7-b624-4990-a929-7b37358e12eb', 'Mid-Coast'),
  ('2c717f77-0446-4bee-ab3b-c05fa3f4bf60', 'Mid-Coast'),
  ('fdda24b1-7cfc-49ec-a068-7bdcd3263c3b', 'Mid-Coast'),
  ('f8facf90-ab84-4b7a-9ad2-7a71099cfca9', 'Mid-Coast'),
  ('57a5b0fb-c46e-4930-8d85-ffcbc5f43aed', 'Mid-Coast'),
  ('11913c3b-56e7-4cb1-9095-1f361b28d22c', 'Mid-Coast'),
  ('56e070d2-dfab-4164-9fb3-b57dd885b8db', 'Mid-Coast'),
  ('63aeb7ab-69f8-4bc5-8a3a-a4e69131e901', 'Mid-Coast'),
  ('4cba76e3-b77a-488b-b36a-5a92d95a425d', 'Mid-Coast'),
  ('e699f426-5fd9-45ed-93c8-00ae2e29634c', 'Mid-Coast'),
  ('16fcfbe6-ec89-4439-ab9c-816b2605c919', 'Moreton Bay'),
  ('68741892-31ae-472e-9069-87847d6667cd', 'Moreton Bay'),
  ('35441ec6-14b3-4e19-8a23-37d67440ac07', 'Moreton Bay'),
  ('f5856b08-b642-4a37-afd2-3cca72f36528', 'Moreton Bay'),
  ('a8aeb89a-bd85-42ff-be64-2be443e5993c', 'Moreton Bay'),
  ('184b752c-6f46-4888-ab66-c6e722d6f5c0', 'Moreton Bay'),
  ('3d87cef7-9adc-4b3b-bb18-ca3936fc498d', 'Moreton Bay'),
  ('3903d6b4-f4a1-4b11-a59c-b5354b2973f4', 'Moreton Bay'),
  ('e1738fe4-c5a1-4913-811a-8341d5733ed8', 'Moreton Bay'),
  ('54b0edd6-4040-4c37-ac02-8d32fb26408e', 'Moreton Bay'),
  ('38b206c8-43e0-4614-b2fb-a9b91e1b033a', 'Muswellbrook'),
  ('921d718b-02fe-4b65-a332-6a557780d8a6', 'Muswellbrook'),
  ('b11b5d09-51d3-4344-8c27-6ec7afc81d22', 'Newcastle'),
  ('694d0266-ecb1-4717-a9f3-a34de99c0287', 'Newcastle'),
  ('227bb7a1-6ebb-4ff2-96bc-9aef2aef674c', 'Newcastle'),
  ('94cff730-e334-4f05-87bc-b54490782970', 'Newcastle'),
  ('d08b1935-c04d-4754-be23-ffdf4cf08ee8', 'Newcastle'),
  ('a8148791-3324-4e64-9a5d-b3f888d98d1f', 'Newcastle'),
  ('35d39068-5d30-4692-96b2-d43bf7181237', 'Newcastle'),
  ('8d6525f6-faad-49f7-b21e-b17a55fc040e', 'Newcastle'),
  ('30ace540-faaa-47f0-b556-80500c589e2d', 'Newcastle'),
  ('b922a6f8-446c-4d2b-b3ca-2e00c8c2c8bb', 'Port Stephens'),
  ('ae7c9e95-5ee7-42d7-a578-a7714a82c296', 'Port Stephens'),
  ('45e53dca-7ea5-4e37-8c78-fb1cb95ef896', 'Port Stephens'),
  ('145a92c7-d7a6-4243-8689-eae01d702285', 'Redland'),
  ('b5dfd9cb-a3d0-4dd8-b0e1-d848f4277583', 'Redland'),
  ('8d6a6e83-2060-4f64-923b-c2d9a4765950', 'Redland'),
  ('b5eda015-8893-47c9-86d6-2d797e059c8a', 'Redland'),
  ('91a26f14-e4a3-48a0-9126-b950bc10589f', 'Redland'),
  ('8a730de3-3c55-4467-b859-d487167aa565', 'Redland'),
  ('fffe6d35-4c82-4700-828c-508ed141e36c', 'Redland'),
  ('a358884a-d54d-4f8b-a653-32a3ba8068de', 'Redland'),
  ('49fd36de-37c9-4979-9065-3a386dec6947', 'Scenic Rim'),
  ('082c3dc7-05e9-4a9d-a781-db465814298f', 'Scenic Rim'),
  ('a54d2957-af3b-4c9f-aaae-b403a86cac8d', 'Scenic Rim'),
  ('201b4a57-56d8-41bb-bf97-48cb3b5cc0f7', 'Scenic Rim'),
  ('beba9f2a-2f8c-4e66-96e7-b4096cec0e38', 'Singleton'),
  ('fca50a28-7297-432f-9130-1cec04cb4b28', 'Somerset'),
  ('cb301238-9127-4669-94d7-848a9a8949c1', 'Somerset'),
  ('ac0d4e44-c721-4cf4-85c6-84d01b687423', 'Somerset'),
  ('40053bb2-3184-46b4-860d-6aefe28da0f0', 'Somerset'),
  ('354781bc-c61a-49ed-ac19-ae683ce01c06', 'Sunshine Coast'),
  ('666064ea-654a-443b-bae0-582ac7c13361', 'Sunshine Coast'),
  ('2f36ed29-83d8-4cc0-89c8-487ab7831aa9', 'Sunshine Coast'),
  ('46866c56-0bdc-44de-9395-ba5e36f48d9b', 'Sunshine Coast'),
  ('59a99756-b131-4dd1-b741-9d439e6dc0f4', 'Sunshine Coast'),
  ('b4798c5e-f72b-4df6-b3f5-06f9d29768a7', 'Sunshine Coast'),
  ('e8160ad0-59fb-44a5-b7f9-24412dd9a642', 'Sunshine Coast'),
  ('02405f38-a7a8-45c9-af0c-7e787a3ad48f', 'Sunshine Coast'),
  ('72e25141-5c93-4169-b655-ce2f300c9769', 'Sunshine Coast'),
  ('4ac76ca2-4325-4c9d-ab7f-097b5ce1e4e4', 'Sunshine Coast'),
  ('35bdf029-315b-4546-9526-471a1955ded4', 'Upper Hunter'),
  ('ebf26b81-73b1-4226-b433-3005f7f9af0d', 'Upper Hunter'),
  ('674311ba-3df4-49c5-befb-dee463525ef0', 'Upper Hunter'),
  ('26828de3-38bf-45ec-945b-93bbdf257425', 'Upper Hunter'),
  ('3f2e8e6f-33c9-409a-97f4-9e6696ebcdb0', 'Upper Hunter')
) AS v (id, council)
WHERE l.id::text = v.id AND l.council IS NULL;

UPDATE public.libraries l SET open = v.open
FROM (VALUES
  ('a2b76082-173c-44d7-8dd8-8b80952d9983', 'Mon: Closed
Tue: 10:00am-5.45pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed'),
  ('9863b56c-806d-48be-aec1-d533197dcce2', 'Mon: Closed
Tue: 10:00am-5.45pm
Wed: 10:00am-5:00pm
Thu: 10:00am-5:00pm
Fri: Closed
Sat: 9:00am-12:00 noon
Sun: Closed'),
  ('2f36ed29-83d8-4cc0-89c8-487ab7831aa9', 'Mon: 8:30am-5:00pm
Tue: 8:30am-6:00pm
Wed: 8:30am-5:00pm
Thu: 8:30am-6:00pm
Fri: 8:30am-5:00pm
Sat: 9:00am-3:00pm
Sun: 9:00am-1:00pm'),
  ('e8160ad0-59fb-44a5-b7f9-24412dd9a642', 'Mon: 8:30am-5:00pm
Tue: 8:30am-5:00pm
Wed: 8:30am-5:00pm
Thu: 8:30am-5:00pm
Fri: 8:30am-5:00pm
Sat: 9:00am-12:00 noon
Sun: Closed'),
  ('72e25141-5c93-4169-b655-ce2f300c9769', 'Mon: 9:00am-5:30pm
Tue: 9:00am-6:00pm
Wed: 9:00am-5:30pm
Thu: 9:00am-6:00pm
Fri: 9:00am-5:30pm
Sat: 9:00am-5:00pm
Sun: Closed'),
  ('4ac76ca2-4325-4c9d-ab7f-097b5ce1e4e4', 'Mon: 9:00am-5:30pm
Tue: 9:00am-6:00pm
Wed: 9:00am-5:30pm
Thu: 9:00am-6:00pm
Fri: 9:00am-5:30pm
Sat: 9:00am-1:00pm
Sun: Closed')
) AS v (id, open)
WHERE l.id::text = v.id AND (l.open IS NULL OR l.open IN ('', '<Null>'));

COMMIT;

-- Check: libraries still without a council (should be 0)
SELECT count(*) AS without_council FROM public.libraries WHERE council IS NULL;
