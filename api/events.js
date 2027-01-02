const { createClient } = require('@supabase/supabase-js');
const { inCoverageArea } = require('./_coverage');

module.exports = async (req, res) => {
  try {
    const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_KEY);

    const { data: all, error } = await supabase.rpc('get_brisbane_events_with_coords');

    if (error) throw new Error(error.message);
    const data = all.filter(e => inCoverageArea({ lat: e.latitude, lng: e.longitude }));

    // Vercel keeps a copy for six hours, so map visits don't each load every event from Supabase
    res.setHeader('Vercel-CDN-Cache-Control', 'max-age=21600');
    return res.status(200).json({ data, count: data.length });

  } catch (error) {
    console.error('Events error:', error);
    return res.status(500).json({ error: error.message });
  }
};
