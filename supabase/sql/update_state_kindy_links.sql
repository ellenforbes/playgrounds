-- Website links for 97 state school kindies: the school's own page instead of a general government page, a directory page or no link.
-- The numbers starting FK- are kindies that aren't in the national register. The map reads their links from here (see childcare-layer.js).
-- Only links in childcare_urls change, and the monthly childcare import leaves that table alone.
-- A link that has been changed since this file was made is left as it is. Safe to run more than once.
-- School websites found with "State and non-state school details", © State of Queensland (Department of Education), CC BY 4.0.
-- The result shows how many links were changed and added. A second run should show 0 and 0.

WITH new_links (service_approval_number, old_url, new_url) AS (VALUES
  ('FK-139', NULL, 'https://alexbayss.eq.edu.au/enrolments/kindy'),
  ('FK-154', NULL, 'https://anakiess.eq.edu.au/enrolments'),
  ('FK-2227', NULL, 'https://greenvaless.eq.edu.au/enrolments/kindergarten'),
  ('FK-2230', NULL, 'https://homesteadss.eq.edu.au/enrolments/kindergarten'),
  ('FK-2231', NULL, 'https://isisfordss.eq.edu.au/enrolments'),
  ('FK-2233', NULL, 'https://jundahss.eq.edu.au/our-school'),
  ('FK-2234', NULL, 'https://kararass.eq.edu.au/enrolments/kindy'),
  ('FK-2235', NULL, 'https://kilcumminss.eq.edu.au/enrolments/kindergarten'),
  ('FK-2236', NULL, 'https://kindonss.eq.edu.au/enrolments'),
  ('FK-2240', NULL, 'https://lakelandss.eq.edu.au/our-school/kindergarten'),
  ('FK-2245', NULL, 'https://lowmeadss.eq.edu.au/enrolments/kindergarten'),
  ('FK-2248', NULL, 'https://millarooss.eq.edu.au/enrolments/kindergarten'),
  ('FK-2254', NULL, 'https://morvenss.eq.edu.au/enrolments/kindy'),
  ('FK-2255', NULL, 'https://mtfoxss.eq.edu.au/enrolments/kindy'),
  ('FK-2258', NULL, 'https://mtsurprisess.eq.edu.au/enrolments'),
  ('FK-2259', NULL, 'https://mungallalass.eq.edu.au/our-school/class-times'),
  ('FK-2260', NULL, 'https://murrayriverupperss.eq.edu.au/enrolments/kindy'),
  ('FK-2261', NULL, 'https://muttaburrass.eq.edu.au/enrolments/kindy'),
  ('FK-2267', NULL, 'https://pentlandss.eq.edu.au/our-school'),
  ('FK-2269', NULL, 'https://prairiess.eq.edu.au/enrolments'),
  ('FK-2272', NULL, 'https://ravenswoodss.eq.edu.au/enrolments/kindergarten'),
  ('FK-2276', NULL, 'https://stlawrencess.eq.edu.au/our-school'),
  ('FK-2277', NULL, 'https://stonehengess.eq.edu.au/enrolments/state-delivered-kindy'),
  ('FK-2279', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/darnley-erub-erwer-uteb'),
  ('FK-2280', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/dauan-island-dauan-ngurpay-lag'),
  ('FK-2282', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/kubin-village-kubin-ngurpay-lag'),
  ('FK-2284', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/boigu-island-malu-kiyay-ngurpay-lag'),
  ('FK-2286', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/st-pauls-village-st-paul-s-ngurpay-lag'),
  ('FK-2288', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/saibai-island-kadhego-ngurpay-lag'),
  ('FK-2289', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/stephen-island-ugar-eruer-uteb'),
  ('FK-2290', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/warraber-island-warraber-ngurpay-lag'),
  ('FK-2293', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/yam-island-iama-ngurpay-lag'),
  ('FK-2294', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/yorke-island-masig-muysaw-ngurpay-lag'),
  ('FK-2297', NULL, 'https://teelbass.eq.edu.au/our-school'),
  ('FK-2298', NULL, 'https://thallonss.eq.edu.au/enrolments/kindy'),
  ('FK-2299', NULL, 'https://thargomindahss.eq.edu.au/curriculum'),
  ('FK-2302', NULL, 'https://valkyriess.eq.edu.au/our-school'),
  ('FK-2304', NULL, 'https://wartburgss.eq.edu.au/curriculum/kindergarten'),
  ('FK-2307', NULL, 'https://westwoodss.eq.edu.au/enrolments'),
  ('FK-2313', NULL, 'https://wyandrass.eq.edu.au/enrolments/kindergarten'),
  ('FK-2315', NULL, 'https://yelarbonss.eq.edu.au/facilities/kindergarten'),
  ('FK-2317', NULL, 'https://yulebass.eq.edu.au/facilities/kindy'),
  ('FK-238', NULL, 'https://bedouriess.eq.edu.au/enrolments/kindergarten'),
  ('FK-245', NULL, 'https://begoniass.eq.edu.au/enrolments/kindy'),
  ('FK-276', NULL, 'https://bollonss.eq.edu.au/enrolments/kindergarten'),
  ('FK-285', NULL, 'https://bororenss.eq.edu.au/curriculum/junior-school/state-delivered-kindy'),
  ('FK-319', NULL, 'https://brooweenass.eq.edu.au/our-school'),
  ('FK-327', NULL, 'https://builyanss.eq.edu.au/our-school/class-times'),
  ('FK-336', NULL, 'https://burketownss.eq.edu.au/our-school/state-delivered-kindergarten'),
  ('FK-371', NULL, 'https://byfieldss.eq.edu.au/enrolments/kindergarten'),
  ('FK-564', NULL, 'https://camerondownsss.eq.edu.au/curriculum'),
  ('FK-566', NULL, 'https://camoowealss.eq.edu.au/curriculum/subjects-and-programs'),
  ('FK-621', NULL, 'https://chillagoess.eq.edu.au/enrolments'),
  ('FK-630', NULL, 'https://clarkecreekss.eq.edu.au/enrolments/kindergarten'),
  ('FK-712', NULL, 'https://dajarrass.eq.edu.au/enrolments'),
  ('FK-737', NULL, 'https://dulaccass.eq.edu.au/enrolments/kindergarten'),
  ('FK-739', NULL, 'https://dunkeldss.eq.edu.au/enrolments'),
  ('FK-741', NULL, 'https://durongsouthss.eq.edu.au/our-school'),
  ('FK-807', NULL, 'https://eromangass.eq.edu.au/enrolments/state-delivered-kindergarten'),
  ('FK-811', NULL, 'https://euloss.eq.edu.au/our-school'),
  ('FK-832', NULL, 'https://forsaythss.eq.edu.au/enrolments'),
  ('SE-00017307', NULL, 'https://corymbiass.eq.edu.au/enrolments/kindy'),
  ('SE-40000624', NULL, 'https://northernpeninsulasc.eq.edu.au/facilities/campuses/bamaga-junior-campus'),
  ('SE-40000628', 'https://startingblocks.gov.au/find-child-care/01HGCQV9FJJ7ZFPQ1AM5XEZVM7/Pormpuraaw-State-School-Kindergarten', 'https://pormpuraawss.eq.edu.au/enrolments'),
  ('SE-40000631', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/badu-island-badhulgaw-ngurpay-lag'),
  ('SE-40000633', 'https://startingblocks.gov.au/find-child-care/01HGCQV9X4WJ74H751597K9DP9/Tagai-State-College-Horn-Island-Narupay-Ngurpay-Mudh-Kindergarten', 'https://tagaisc.eq.edu.au/facilities/campuses/horn-island-narupay-ngurpay-mudh'),
  ('SE-40000635', NULL, 'https://northernpeninsulasc.eq.edu.au/our-school/class-times'),
  ('SE-40000637', 'https://startingblocks.gov.au/find-child-care/01HPH44473CFX7SV5Q4S8BXHBW/Tagai-State-College-Murray-Island-Mer-Eruer-Uteb-Kindergarten', 'https://tagaisc.eq.edu.au/facilities/campuses/murray-island-mer-eruer-uteb'),
  ('SE-40000638', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/coconut-island-poruma-ngurpay-lag'),
  ('SE-40000645', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/thursday-island-primary-waybeni-buway-ngurpay-mudh'),
  ('SE-40000654', 'https://toddle.com.au/centres/yarrabah-state-school-kindergarten', 'https://yarrabahss.eq.edu.au/enrolments'),
  ('SE-40000669', 'https://startingblocks.gov.au/find-child-care/01HGCQVBX9YR02FRAG5XDNRBC0/Bwgcolman-Community-School-Palm-Island-Kindergarten', 'https://bwgcolmancs.eq.edu.au/enrolments/kindergarten'),
  ('SE-40000670', 'https://startingblocks.gov.au/find-child-care/01HGCQVBY9CHCJ9YVVHVMHPJ3T/Doomadgee-State-School-Kindergarten', 'https://doomadgeess.eq.edu.au/enrolments/kindergarten'),
  ('SE-40000673', 'https://startingblocks.gov.au/find-child-care/01HGCQVC8PP8B4EYNGNRAG94NX/Cherbourg-State-School-Kindergarten', 'https://cherbourgss.eq.edu.au/enrolments/kindergarten'),
  ('SE-40001089', NULL, 'https://lockhartss.eq.edu.au/enrolments'),
  ('SE-40001092', NULL, 'https://tagaisc.eq.edu.au/facilities/campuses/mabuyag-island-mabuygiw-ngurpay-lag'),
  ('SE-40006262', NULL, 'https://westerncapecollege.eq.edu.au/facilities/campuses/mapoon-campus'),
  ('SE-40006653', NULL, 'https://aramacss.eq.edu.au/enrolments/kindy'),
  ('SE-40008562', 'https://startingblocks.gov.au/find-child-care/01HGCQZ4BGTB9GDF33D6ET044F/Augathella-State-School-Kindergarten', 'https://augathellass.eq.edu.au/enrolments'),
  ('SE-40008574', NULL, 'https://bouliass.eq.edu.au/enrolments/kindergarten'),
  ('SE-40015091', 'https://startingblocks.gov.au/find-child-care/01KEAAQW6J3W4VKVA25V39CJQE/Moonie-State-School-Kindergarten', 'https://mooniess.eq.edu.au/enrolments'),
  ('SE-40017592', NULL, 'https://bauhiniass.eq.edu.au/enrolments/kindergarten'),
  ('SE-40017692', NULL, 'https://neboss.eq.edu.au/curriculum/kindy'),
  ('SE-40017695', NULL, 'https://rosedaless.eq.edu.au/enrolments/kindergarten'),
  ('SE-40017717', NULL, 'https://tamboss.eq.edu.au/enrolments/enrolling-at-our-school'),
  ('SE-40017735', NULL, 'https://croydonss.eq.edu.au/enrolments'),
  ('SE-40017737', NULL, 'https://georgetownss.eq.edu.au/enrolments'),
  ('SE-40022945', NULL, 'https://wongabchss.eq.edu.au/enrolments'),
  ('SE-40022951', NULL, 'https://mtgarnetss.eq.edu.au/enrolments'),
  ('SE-40023002', NULL, 'https://rainbowbeachss.eq.edu.au/our-school/kindergarten'),
  ('SE-40023030', 'https://toddle.com.au/centres/bell-state-school-kindergarten', 'https://bellss.eq.edu.au/our-school'),
  ('SE-40023241', NULL, 'https://glendenss.eq.edu.au/enrolments/kindergarten'),
  ('SE-40023511', 'https://startingblocks.gov.au/find-child-care/01HGCR5ND4N833XYXD2A7KNT4X/Russell-Island-State-School-Kindergarten', 'https://russellislandss.eq.edu.au/enrolments/kindergarten'),
  ('SE-40023799', NULL, 'https://wintonss.eq.edu.au/curriculum/kindy'),
  ('SE-40025575', NULL, 'https://talwoodss.eq.edu.au/enrolments/kindergarten'),
  ('SE-40027222', 'https://startingblocks.gov.au/find-child-care/01HGCR717P7V05K0QG29SX7PHA/Aurukun-State-School-Kindergarten', 'https://aurukunss.eq.edu.au/enrolments'),
  ('SE-40029834', NULL, 'https://koganss.eq.edu.au/our-school')
),
changed AS (
  UPDATE public.childcare_urls u
  SET url = n.new_url, updated_at = now()
  FROM new_links n
  WHERE u.service_approval_number = n.service_approval_number
    AND u.url IS NOT DISTINCT FROM n.old_url
    AND u.url IS DISTINCT FROM n.new_url
  RETURNING 1
),
added AS (
  INSERT INTO public.childcare_urls (service_approval_number, url)
  SELECT n.service_approval_number, n.new_url
  FROM new_links n
  WHERE NOT EXISTS (SELECT 1 FROM public.childcare_urls u WHERE u.service_approval_number = n.service_approval_number)
  RETURNING 1
)
SELECT (SELECT count(*) FROM changed) AS links_changed,
       (SELECT count(*) FROM added)   AS links_added;
