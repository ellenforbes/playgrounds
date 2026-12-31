/**
 * api/playground-stats.js
 *
 * Everything the statistics page shows about playgrounds and children, worked out fresh from Supabase:
 *   councils  one row per council, with children from population_by_age_lga (newest year)
 *   areas     one row per SA2 area, with children from abs_population_sa2 (Census 2021)
 *
 * Features (shade, toilets, ...) are only counted for playgrounds that have been checked, because
 * a blank on an unchecked playground means "not known" rather than "no".
 */

const { createClient } = require('@supabase/supabase-js');

const COUNCILS = [
  'Brisbane', 'Gold Coast', 'Ipswich', 'Lockyer Valley', 'Logan', 'Moreton Bay', 'Noosa',
  'Redland', 'Scenic Rim', 'Somerset', 'Sunshine Coast',
  'Cessnock', 'Dungog', 'Lake Macquarie', 'Maitland', 'Mid-Coast', 'Muswellbrook',
  'Newcastle', 'Port Stephens', 'Singleton', 'Upper Hunter',
];

const CHECKED = ['Digital', 'Field Visit'];

const newCounts = () => ({
  total_playgrounds: 0, checked: 0,
  with_shade: 0, with_water_play: 0, with_toilet: 0, fenced: 0, accessible: 0,
});

function count(row, p) {
  row.total_playgrounds++;
  if (!CHECKED.includes(p.verified)) return;
  row.checked++;
  if (p.shade && p.shade !== 'No Shade')     row.with_shade++;
  if (p.water_play)                          row.with_water_play++;
  if (p.toilet)                              row.with_toilet++;
  if (p.fencing && p.fencing !== 'No Fence') row.fenced++;
  if (p.accessible)                          row.accessible++;
}

async function read(query) {
  const { data, error } = await query.limit(10000);
  if (error) throw new Error(error.message);
  return data;
}

// playground uid → SA2. Uses the older lookup until the "Update Statistics Areas" job has filled playground_sa2.
async function readAreas(supabase) {
  const { data } = await supabase.from('playground_sa2').select('uid, sa2_code, sa2_name').limit(10000);
  const rows = data?.length ? data : (await read(
    supabase.from('abs_sa_playground_lookup').select('uid, SA2_CODE21, SA2_NAME21')
  )).map(r => ({ uid: r.uid, sa2_code: r.SA2_CODE21, sa2_name: r.SA2_NAME21 }));
  return new Map(rows.map(r => [String(r.uid), r]));
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');

  try {
    const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_KEY);

    const [playgrounds, areaOf, censusRows, councilRows] = await Promise.all([
      read(supabase.from('playgrounds_main')
        .select('uid, lga, verified, shade, water_play, toilet, fencing, accessible').in('lga', COUNCILS)),
      readAreas(supabase),
      read(supabase.from('abs_population_sa2')
        .select('SA2_CODE_2021, Age_yr_0_4_P, Age_yr_5_9_P, Age_yr_10_14_P')),
      read(supabase.from('population_by_age_lga').select('lga_name, year, y0_4, y5_9, y10_14').order('year')),
    ]);

    const councils = Object.fromEntries(COUNCILS.map(lga => [lga, { lga, ...newCounts() }]));
    const areas = {};
    for (const p of playgrounds) {
      count(councils[p.lga], p);
      const sa2 = areaOf.get(String(p.uid));
      if (!sa2) continue;
      const area = areas[sa2.sa2_code] ??= {
        sa2_code: String(sa2.sa2_code), sa2_name: sa2.sa2_name, in: {}, ...newCounts(),
      };
      count(area, p);
      area.in[p.lga] = (area.in[p.lga] ?? 0) + 1;
    }

    // Some SA2 areas cross a council border. Each is listed once, under the council with most of its playgrounds.
    const census = new Map(censusRows.map(r => [String(r.SA2_CODE_2021), r]));
    const areaRows = Object.values(areas).map(({ in: byCouncil, ...area }) => {
      const pop = census.get(area.sa2_code);
      return {
        ...area,
        lga: Object.entries(byCouncil).sort((a, b) => b[1] - a[1])[0][0],
        age_0_4: pop?.Age_yr_0_4_P ?? null, age_5_9: pop?.Age_yr_5_9_P ?? null, age_10_14: pop?.Age_yr_10_14_P ?? null,
      };
    });

    // Sorted by year, so the newest year wins. A council that isn't in the table (Noosa) uses its SA2 areas instead.
    const population = Object.fromEntries(councilRows.map(r => [r.lga_name, r]));
    for (const c of Object.values(councils)) {
      const pop = population[c.lga];
      const own = areaRows.filter(a => a.lga === c.lga);
      const sum = age => own.reduce((s, a) => s + (a[age] ?? 0), 0);
      c.population_year = pop?.year ?? 2021;
      c.age_0_4   = pop?.y0_4   ?? sum('age_0_4');
      c.age_5_9   = pop?.y5_9   ?? sum('age_5_9');
      c.age_10_14 = pop?.y10_14 ?? sum('age_10_14');
    }

    return res.status(200).json({ councils: Object.values(councils), areas: areaRows });

  } catch (err) {
    console.error('[playground-stats.js]', err.message);
    return res.status(500).json({ error: err.message });
  }
};
