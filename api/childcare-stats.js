/**
 * api/childcare-stats.js
 *
 * Childcare centres and approved places for the statistics page, worked out fresh from Supabase:
 *   councils  one row per Queensland council, with children from population_by_age_lga or _qld_areas.json (newest year)
 *   areas     one row per Queensland SA2 area, with children from abs_population_sa2 (Census 2021)
 * Councils and areas without a centre are included, with zero places.
 *
 * A centre has one number of approved places, however many services it offers, so each centre is counted once:
 *   daycare  long day care, usually from birth (many also run a kindergarten program or take school children)
 *   kindy    preschool or kindergarten, for children from about 3. Some kindies are registered as long day care too,
 *            so a centre approved only for children from 3 or older also counts as a kindy.
 *   school   only before school, after school or vacation care
 * Family day care schemes are counted separately: they have no approved places, and their address is an office.
 * daycare_kindy_centres is how many of the daycares run a kindergarten program: ticked in the register, or on the Free Kindy
 * Finder (childcare_free_kindy). State school kindies that are only on the finder aren't counted anywhere here.
 * Centres marked as temporarily closed are only counted in temporarily_closed.
 */

const { createClient } = require('@supabase/supabase-js');
const QLD = require('./_qld_areas.json');  // made by event_scrapers/build_qld_areas.py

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
  centres: 0, daycare_centres: 0, daycare_kindy_centres: 0, daycare_places: 0, kindy_centres: 0, kindy_places: 0, school_centres: 0, school_places: 0,
  rated: 0, exceeding: 0, meeting: 0, working_towards: 0, family_day_care: 0, temporarily_closed: 0,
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

function count(row, c, freeKindy) {
  if (isYes(c.temporarily_closed)) { row.temporarily_closed++; return; }
  if (c.service_type === 'Family Day Care') { row.family_day_care++; return; }
  const group = groupOf(c);
  row.centres++;
  row[`${group}_centres`]++;
  if (group === 'daycare' && (freeKindy.has(c.service_approval_number) || KINDERGARTEN.some(key => isYes(c[key])))) row.daycare_kindy_centres++;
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

    const [centres, matches, censusRows, councilRows, freeKindyRows] = await Promise.all([
      read(supabase.from('childcare_queensland')
        .select(['service_approval_number', 'service_type', 'number_of_approved_places', 'overall_rating', 'temporarily_closed',
          'conditions_on_approval', 'long_day_care', ...KINDERGARTEN].join(', '))),
      read(supabase.from('childcare_areas').select('service_approval_number, lga, sa2_code, sa2_name')),
      read(supabase.from('abs_population_sa2').select('SA2_CODE_2021, Age_yr_4_P, Age_yr_0_4_P, Age_yr_5_9_P, Age_yr_10_14_P')
        .gte('SA2_CODE_2021', 300000000).lt('SA2_CODE_2021', 400000000)),
      read(supabase.from('population_by_age_lga').select('lga_name, year, y0_4, y5_9, y10_14').order('year')),
      read(supabase.from('childcare_free_kindy').select('centre_id'))
        .catch(err => { console.error('[childcare-stats.js]', err.message); return []; }),
    ]);
    const freeKindy = new Set(freeKindyRows.map(k => k.centre_id));

    const areaOf = new Map(matches.map(m => [m.service_approval_number, m]));
    const councils = Object.fromEntries(QLD.councils.map(c => [c.lga, { ...c, ...newCounts() }]));
    const areas = Object.fromEntries(QLD.areas.map(a => [a.sa2_code, { ...a, in: {}, ...newCounts() }]));

    // Sorted by year, so the newest year wins
    for (const r of councilRows) {
      const c = councils[r.lga_name];
      if (!c || r.year < c.population_year) continue;
      Object.assign(c, { population_year: r.year, age_0_4: r.y0_4, age_5_9: r.y5_9, age_10_14: r.y10_14 });
    }

    for (const c of centres) {
      const place = areaOf.get(c.service_approval_number);
      if (!place) continue;
      const area = areas[place.sa2_code];
      if (!councils[place.lga] || !area) continue;
      count(councils[place.lga], c, freeKindy);
      count(area, c, freeKindy);
      if (isYes(c.temporarily_closed)) continue;
      area.in[place.lga] = (area.in[place.lga] ?? 0) + 1;
    }

    // Some SA2 areas cross a council border. Each is listed once, with the council that has most of its centres first.
    const census = new Map(censusRows.map(r => [String(r.SA2_CODE_2021), r]));
    const areaRows = Object.values(areas).map(({ in: byCouncil, lgas, ...area }) => {
      const pop = census.get(area.sa2_code);
      return {
        ...area,
        lgas: [...new Set([...Object.keys(byCouncil).sort((a, b) => byCouncil[b] - byCouncil[a]).slice(0, 1), ...lgas])],
        age_4: pop?.Age_yr_4_P ?? null,
        age_0_4: pop?.Age_yr_0_4_P ?? null, age_5_9: pop?.Age_yr_5_9_P ?? null, age_10_14: pop?.Age_yr_10_14_P ?? null,
      };
    }).filter(a => a.centres || a.family_day_care || a.age_0_4 || a.age_5_9 || a.age_10_14);  // not airports, forests or ports

    return res.status(200).json({ councils: Object.values(councils), areas: areaRows, free_kindy: freeKindy.size > 0 });

  } catch (err) {
    console.error('[childcare-stats.js]', err.message);
    return res.status(500).json({ error: err.message });
  }
};
