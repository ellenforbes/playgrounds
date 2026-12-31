const { createClient } = require('@supabase/supabase-js');

// The site covers the Hunter Region northwards. This leaves out everything south of Lake Macquarie
// (Central Coast, Sydney, ACT) and NSW west of the Upper Hunter (e.g. Forbes). The map and its search
// only show playgrounds in this list, so they're hidden from the site but still in Supabase.
const inCoverageArea = ({ lat, lng }) => lat > -33.2 && (lat > -29 || lng > 149.7);

module.exports = async (req, res) => {
  try {
    const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_KEY);

    const [{ data: all, error }, transit] = await Promise.all([
      supabase.from('playgrounds_search_mv').select('*'),
      supabase.from('playground_transit').select('uid, rating, mode, route, every_minutes, stop_distance_m')
    ]);

    if (error) throw new Error(error.message);
    const data = all.filter(inCoverageArea);

    // Public transport ratings. If they can't be loaded, the map still works without them.
    if (transit.error) console.error('Transport ratings error:', transit.error.message);
    const ratings = new Map((transit.data || []).map(({ uid, ...rating }) => [uid, rating]));
    for (const playground of data) playground.transit = ratings.get(playground.uid) || null;

    // Vercel keeps a copy for 5 minutes, so edits can take about that long to show. Errors aren't kept.
    res.setHeader('Vercel-CDN-Cache-Control', 'max-age=300');

    return res.status(200).json({ data, count: data.length });

  } catch (error) {
    console.error('Search index error:', error);
    return res.status(500).json({ error: error.message });
  }
};
