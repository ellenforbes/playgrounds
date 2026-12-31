-- Remove Paris Play Cafe (Toowong), which has closed. This can't be undone from Supabase.
-- To add it back: Hospitality Venue, Exists: Not Digitally Classifiable, last visit 2025-10-14,
-- -27.4852315, 152.9921594, https://www.instagram.com/p/CpzpmqPvrvX/?hl=en
-- Should return one row: Paris Play Cafe, Toowong.
delete from public.playgrounds_main
where uid = '872a71d5-55d6-40cb-a549-36c52d2a22b9' and name = 'Paris Play Cafe'
returning name, suburb;
