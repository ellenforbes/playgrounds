/**
 * api/childcare-stats.js
 *
 * Childcare centres and approved places for the statistics page, worked out fresh from Supabase:
 *   councils  one row per Queensland council that has a centre
 *   areas     one row per SA2 area that has a centre, with children from abs_population_sa2 (Census 2021)
 *
 * A centre has one number of approved places, however many services it offers, so each centre is counted once:
 *   early   long day care, preschool or kindergarten (mostly under school age; some also take school children)
 *   school  only before school, after school or vacation care
 * Family day care schemes are counted separately: they have no approved places, and their address is an office.
 * Centres marked as temporarily closed are left out.
 */

const { createClient } = require('@supabase/supabase-js');

const EARLY = ['long_day_care', 'preschool_kindergarten_part_of_school', 'preschool_kindergarten_stand_alone'];
const RATINGS = { 'Excellent': 'exceeding', 'Exceeding NQS': 'exceeding', 'Meeting NQS': 'meeting' };

const isYes = value => String(value ?? '').trim().toLowerCase() === 'yes';

const newCounts = () => ({
  centres: 0, early_centres: 0, early_places: 0, school_centres: 0, school_places: 0,
  rated: 0, exceeding: 0, meeting: 0, working_towards: 0, family_day_care: 0,
});

function count(row, c) {
  if (c.service_type === 'Family Day Care') { row.family_day_care++; return; }
  const group = EARLY.some(key => isYes(c[key])) ? 'early' : 'school';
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
        .select(['service_approval_number', 'service_type', 'number_of_approved_places', 'overall_rating', 'temporarily_closed', ...EARLY].join(', '))),
      read(supabase.from('childcare_areas').select('service_approval_number, lga, sa2_code, sa2_name')),
      read(supabase.from('abs_population_sa2').select('SA2_CODE_2021, Age_yr_0_4_P, Age_yr_5_9_P, Age_yr_10_14_P')),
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
        age_0_4: pop?.Age_yr_0_4_P ?? null, age_5_9: pop?.Age_yr_5_9_P ?? null, age_10_14: pop?.Age_yr_10_14_P ?? null,
      };
    });

    return res.status(200).json({ councils: Object.values(councils), areas: areaRows });

  } catch (err) {
    console.error('[childcare-stats.js]', err.message);
    return res.status(500).json({ error: err.message });
  }
};
