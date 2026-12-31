/**
 * api/childcare-stats.js
 *
 * Childcare centres and approved places for the statistics page, worked out fresh from Supabase:
 *   councils  one row per Queensland council that has a centre
 *   areas     one row per SA2 area that has a centre, with children from abs_population_sa2 (Census 2021)
 *
 * A centre has one number of approved places, however many services it offers, so each centre is counted once:
 *   daycare  long day care, usually from birth (many also run a kindergarten program or take school children)
 *   kindy    preschool or kindergarten, for children from about 3. Some kindies are registered as long day care too,
 *            so a centre approved only for children from 3 or older also counts as a kindy.
 *   school   only before school, after school or vacation care
 * Family day care schemes are counted separately: they have no approved places, and their address is an office.
 * Centres marked as temporarily closed are left out.
 */

const { createClient } = require('@supabase/supabase-js');

const KINDERGARTEN = ['preschool_kindergarten_part_of_school', 'preschool_kindergarten_stand_alone'];
const KINDY_FROM_MONTHS = 36;
// Confirmed kindies that the starting age misses (none given, or from 2 and a half). Keep the same list in childcare-layer.js.
const KNOWN_KINDIES = [
  'SE-00002038',  // Westside Christian College Kindergarten
  'SE-00000060',  // Citipointe Kindergarten
  'SE-00002221',  // Bethania Lutheran Kindergarten
  'SE-00000022',  // Flourish Kinder
];
const RATINGS = { 'Excellent': 'exceeding', 'Exceeding NQS': 'exceeding', 'Meeting NQS': 'meeting' };

const isYes = value => String(value ?? '').trim().toLowerCase() === 'yes';

const newCounts = () => ({
  centres: 0, daycare_centres: 0, daycare_places: 0, kindy_centres: 0, kindy_places: 0, school_centres: 0, school_places: 0,
  rated: 0, exceeding: 0, meeting: 0, working_towards: 0, family_day_care: 0,
});

// The youngest age in "approved to provide education and care to children from 36 months ...", in months.
// Some approvals give an age for each building, so every age is read. Null if none is given.
function startingAge(conditions) {
  const ages = [...String(conditions ?? '').matchAll(/children (?:aged )?from (birth|\w+ weeks|(\d+(?:\.\d+)?) (month|year))/gi)]
    .map(([, , number, unit]) => number ? Number(number) * (unit.toLowerCase() === 'year' ? 12 : 1) : 0);
  return ages.length ? Math.min(...ages) : null;
}

function groupOf(c) {
  if (KNOWN_KINDIES.includes(c.service_approval_number)) return 'kindy';
  if (isYes(c.long_day_care)) return startingAge(c.conditions_on_approval) >= KINDY_FROM_MONTHS ? 'kindy' : 'daycare';
  return KINDERGARTEN.some(key => isYes(c[key])) ? 'kindy' : 'school';
}

function count(row, c) {
  if (c.service_type === 'Family Day Care') { row.family_day_care++; return; }
  const group = groupOf(c);
  row.centres++;
  row[`${group}_centres`]++;
  row[`${group}_places`] += c.number_of_approved_places ?? 0;
  if (!c.overall_rating) return;
  row.rated++;
  row[RATINGS[c.overall_rating] ?? 'working_towards']++;
}

async function read(query) {
  const { data, error } = await query.limit(10000);
  if (error) throw new Error(error.message);
  return data;
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');

  try {
    const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_KEY);

    const [centres, matches, censusRows] = await Promise.all([
      read(supabase.from('childcare_queensland')
        .select(['service_approval_number', 'service_type', 'number_of_approved_places', 'overall_rating', 'temporarily_closed',
          'conditions_on_approval', 'long_day_care', ...KINDERGARTEN].join(', '))),
      read(supabase.from('childcare_areas').select('service_approval_number, lga, sa2_code, sa2_name')),
      read(supabase.from('abs_population_sa2').select('SA2_CODE_2021, Age_yr_4_P, Age_yr_0_4_P, Age_yr_5_9_P, Age_yr_10_14_P')),
    ]);

    const areaOf = new Map(matches.map(m => [m.service_approval_number, m]));
    const councils = {};
    const areas = {};
    for (const c of centres) {
      const place = areaOf.get(c.service_approval_number);
      if (!place || isYes(c.temporarily_closed)) continue;
      count(councils[place.lga] ??= { lga: place.lga, ...newCounts() }, c);
      const area = areas[place.sa2_code] ??= {
        sa2_code: String(place.sa2_code), sa2_name: place.sa2_name, in: {}, ...newCounts(),
      };
      count(area, c);
      area.in[place.lga] = (area.in[place.lga] ?? 0) + 1;
    }

    // Some SA2 areas cross a council border. Each is listed once, under the council with most of its centres.
    const census = new Map(censusRows.map(r => [String(r.SA2_CODE_2021), r]));
    const areaRows = Object.values(areas).map(({ in: byCouncil, ...area }) => {
      const pop = census.get(area.sa2_code);
      return {
        ...area,
        lga: Object.entries(byCouncil).sort((a, b) => b[1] - a[1])[0][0],
        age_4: pop?.Age_yr_4_P ?? null,
        age_0_4: pop?.Age_yr_0_4_P ?? null, age_5_9: pop?.Age_yr_5_9_P ?? null, age_10_14: pop?.Age_yr_10_14_P ?? null,
      };
    });

    return res.status(200).json({ councils: Object.values(councils), areas: areaRows });

  } catch (err) {
    console.error('[childcare-stats.js]', err.message);
    return res.status(500).json({ error: err.message });
  }
};
