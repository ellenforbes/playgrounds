const { createClient } = require('@supabase/supabase-js');
const { inCoverageArea } = require('./_coverage');

module.exports = async (req, res) => {
  try {
    const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_KEY);

    const [{ data: all, error }, transit, cafes, cafeEdits] = await Promise.all([
      supabase.from('playgrounds_search_mv').select('*'),
      supabase.from('playground_transit').select('uid, rating, mode, route, every_minutes, stop_distance_m'),
      supabase.from('playground_cafes').select('uid, name, distance_m'),
      supabase.from('playground_cafe_edits').select('uid, no_cafe, name, distance_m')
    ]);

    if (error) throw new Error(error.message);
    // The map and its search only show playgrounds in this list
    const data = all.filter(inCoverageArea);

    // Public transport ratings. If they can't be loaded, the map still works without them.
    if (transit.error) console.error('Transport ratings error:', transit.error.message);
    const ratings = new Map((transit.data || []).map(({ uid, ...rating }) => [uid, rating]));
    for (const playground of data) playground.transit = ratings.get(playground.uid) || null;

    // The nearest cafe, for playgrounds with one within 200 m. Approved corrections win over OpenStreetMap.
    // Both lists are needed, or a cafe marked as not there could come back. The map works without them too.
    const cafeError = cafes.error || cafeEdits.error;
    if (cafeError) console.error('Cafes error:', cafeError.message);
    const nearest = new Map(cafeError ? [] : [...cafes.data, ...cafeEdits.data].map(({ uid, ...cafe }) => [uid, cafe]));
    for (const playground of data) {
      const { no_cafe = false, ...cafe } = nearest.get(playground.uid) || {};
      playground.cafe = nearest.has(playground.uid) && !no_cafe ? cafe : null;
      if (no_cafe) playground.no_cafe = true;
    }

    // Vercel keeps a copy for 5 minutes, so edits can take about that long to show. Errors aren't kept.
    res.setHeader('Vercel-CDN-Cache-Control', 'max-age=300');

    return res.status(200).json({ data, count: data.length });

  } catch (error) {
    console.error('Search index error:', error);
    return res.status(500).json({ error: error.message });
  }
};
