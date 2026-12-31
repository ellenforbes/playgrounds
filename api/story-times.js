/**
 * api/story-times.js
 *
 * Baby rhyme, toddler and story time sessions a week, per 1,000 children aged 0–4, by council.
 *
 * Only councils whose event listings include their regular library sessions can be compared. To add one,
 * add its table to SOURCES. Tables that store local time labelled as UTC (the Hunter councils) would need that handled.
 *
 * Libraries pause sessions over the holidays and Brisbane only lists about four weeks ahead, so this uses
 * the first two full weeks (Monday to Sunday) in the next four in which every council has sessions listed.
 */

const { createClient } = require('@supabase/supabase-js');

const SOURCES = [
  { lga: 'Brisbane',   table: 'brisbane_events',   title: 'subject', start: 'start_datetime' },
  { lga: 'Gold Coast', table: 'events_goldcoast',  title: 'title',   start: 'datetime' },
  { lga: 'Redland',    table: 'events_redland',    title: 'title',   start: 'datetime' },
];

const DAY = 24 * 60 * 60 * 1000;
const BRISBANE_TIME = 10 * 60 * 60 * 1000;

function kindOf(title) {
  if (/story ?time.*\bpark\b|\bin the park\b.*(rhyme|time)|(rhyme|toddler ?time).*\bin the park\b/i.test(title)) return 'park';
  if (/rhyme|baby ?time/i.test(title)) return 'baby';
  if (/toddler ?time/i.test(title))    return 'toddler';
  if (/story ?time/i.test(title))      return 'story';
  return null;
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');

  try {
    const supabase = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_KEY);

    // Days are counted in Brisbane time. Day 0 (1 January 1970) was a Thursday, so day 4 was a Monday.
    const today = Math.floor((Date.now() + BRISBANE_TIME) / DAY);
    const firstMonday = today + ((4 - today) % 7 + 7) % 7;
    const dayStart = day => new Date(day * DAY - BRISBANE_TIME).toISOString();

    const [{ data: population, error: popError }, ...lists] = await Promise.all([
      supabase.from('population_by_age_lga').select('lga_name, year, y0_4')
        .in('lga_name', SOURCES.map(s => s.lga)).order('year'),
      ...SOURCES.map(s => supabase.from(s.table).select(`${s.title}, ${s.start}, location`)
        .gte(s.start, dayStart(firstMonday)).lt(s.start, dayStart(firstMonday + 28)).limit(10000)),
    ]);
    if (popError) throw new Error(popError.message);

    // sessions[council][week] = { baby, toddler, story, park }
    const sessions = SOURCES.map((s, i) => {
      if (lists[i].error) throw new Error(lists[i].error.message);
      const weeks = Array.from({ length: 4 }, () => ({ baby: 0, toddler: 0, story: 0, park: 0 }));
      const seen = new Set();
      for (const e of lists[i].data) {
        const kind = kindOf(e[s.title] ?? '');
        const key = `${e[s.title]}|${e.location}|${e[s.start]}`.toLowerCase();
        if (!kind || seen.has(key)) continue;
        seen.add(key);
        const day = Math.floor((Date.parse(e[s.start]) + BRISBANE_TIME) / DAY);
        weeks[Math.floor((day - firstMonday) / 7)][kind]++;
      }
      return weeks;
    });

    const running = week => sessions.every(w => w[week].baby + w[week].toddler + w[week].story > 0);
    const week = [0, 1, 2].find(w => running(w) && running(w + 1));
    if (week === undefined) return res.status(200).json({ from: null, to: null, data: [] });

    const children = Object.fromEntries(population.map(r => [r.lga_name, r]));
    const date = day => new Date(day * DAY).toISOString().slice(0, 10);
    const data = SOURCES.map((s, i) => {
      const row = { lga: s.lga, age_0_4: children[s.lga]?.y0_4 ?? null, population_year: children[s.lga]?.year ?? null };
      for (const kind of ['baby', 'toddler', 'story', 'park']) {
        row[kind] = (sessions[i][week][kind] + sessions[i][week + 1][kind]) / 2;  // a week
      }
      return row;
    });

    return res.status(200).json({ from: date(firstMonday + week * 7), to: date(firstMonday + week * 7 + 13), data });

  } catch (err) {
    console.error('[story-times.js]', err.message);
    return res.status(500).json({ error: err.message });
  }
};
