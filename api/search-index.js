const { createClient } = require('@supabase/supabase-js');

module.exports = async (req, res) => {
  try {
    const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_KEY);

    const { data, error } = await supabase.from('playgrounds_search_mv').select('*');

    if (error) throw new Error(error.message);

    // Vercel keeps a copy for 5 minutes, so edits can take about that long to show. Errors aren't kept.
    res.setHeader('Vercel-CDN-Cache-Control', 'max-age=300');

    return res.status(200).json({ data, count: data.length });

  } catch (error) {
    console.error('Search index error:', error);
    return res.status(500).json({ error: error.message });
  }
};
