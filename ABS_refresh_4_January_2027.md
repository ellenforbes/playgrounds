# Refreshing the council population figures

**When:** Monday 4 January 2027, from 8am Brisbane time (the ABS says its website is back at 9am AEDT).

**Why:** the statistics page uses your `population_by_age_lga` table for council totals. It holds 2024 figures
for 20 councils, and Noosa is missing. The ABS published its 2025 figures on 27 August 2026.
The Childcare tab covers all 78 Queensland councils. The ones missing from the table use 2024 figures saved in
`api/_qld_areas.json`, so the refresh needs to include every Queensland council to keep them all on the same year.

## What to do

1. Open https://www.abs.gov.au/statistics/people/population/regional-population-age-and-sex and check it loads
   without the "website is currently unavailable" message. If it's still down, try again the next day.
2. Open Claude in the playgrounds project and paste this:

   > The ABS website is back. Please write a script and a GitHub job that refresh my `population_by_age_lga`
   > table from the ABS "Regional population by age and sex" release, for 88 councils: all 78 Queensland councils
   > (including Noosa) and the 10 Hunter councils on my statistics page.
   >
   > - Before changing anything, compare the ABS 2024 figures with the 20 rows I already have, to confirm it's the
   >   same data. Tell me about any differences.
   > - Add 2025 as new rows and keep 2024. The statistics page already uses the newest year for each council.
   > - Spell the council names exactly as in `api/_qld_areas.json` and `api/playground-stats.js`, or the page won't
   >   find them.
   > - Stop without saving if any council or age group is missing.
   > - Run it once a year in September, because the ABS publishes in late August, and let me start it by hand too.
   > - Test it in preview first, and give me any SQL to run myself.

3. Run any SQL Claude gives you, then ask Claude to commit and push.
4. In GitHub, go to **Actions**, choose the new job, then **Run workflow**.
5. Open the statistics page. On the Playgrounds tab, "Children by council" should say **ABS population, 2025**, with no
   mention of 2024 or 2021. On the Childcare tab, the cards should say **ABS population, 2025** too, with no mention of 2024.

## Good to know

- After this, the figures refresh by themselves every September.
- The SA2 table uses 2021 Census figures and isn't part of this refresh. It can be updated when the ABS releases
  2026 Census results.
