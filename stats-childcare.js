'use strict';

/* The Childcare tab of the statistics page. Uses the state, helpers and charts in stats.js, which loads after it. */

const childcare = { councils: null, areas: [], sortCol: 'daycare_ratio', sortDir: 'asc' };

const NO_CENTRES = {
  centres: 0, daycare_centres: 0, daycare_places: 0, kindy_centres: 0, kindy_places: 0, school_centres: 0, school_places: 0,
  rated: 0, exceeding: 0, meeting: 0, working_towards: 0, family_day_care: 0,
};
const MIN_CHILDREN = 100;  // with fewer children aged 0-4 than this, places per 100 children says very little

const KINDY_COLOR = '#d97706';

const per100 = (places, children) => children > 0 ? (places / children) * 100 : null;
const fmt1   = n => n == null ? '—' : n.toFixed(1);

function withRates(row) {
  const known = row.age_0_4 != null;
  return {
    ...row,
    age_5_14:      known ? row.age_5_9 + row.age_10_14 : null,
    daycare_ratio: known ? per100(row.daycare_places, row.age_0_4) : null,
    kindy_ratio:   row.age_4 != null ? per100(row.kindy_places, row.age_4) : null,
    school_ratio:  known ? per100(row.school_places, row.age_5_9 + row.age_10_14) : null,
    pct_exceeding: pctOf(row.exceeding, row.rated),
    pct_working:   pctOf(row.working_towards, row.rated),
  };
}

// Called once the playground figures are in, because the council populations come from them
function prepareChildcare(data) {
  childcare.councils = null;
  childcare.areas = [];
  if (!data) return;

  // Areas with a playground but no childcare centre belong in the list too, with zero places
  const population = Object.fromEntries(state.councils.map(c => [c.lga, c]));
  const councils   = data.councils.filter(c => population[c.lga]);
  const covered    = new Set(councils.map(c => c.lga));
  const hasCentre  = new Set(data.areas.map(a => a.sa2_code));
  const without = state.areas.filter(a => !hasCentre.has(a.sa2_code)).map(a => ({
    sa2_code: a.sa2_code, sa2_name: a.sa2_name, lga: a.lga,
    age_4: a.age_4, age_0_4: a.age_0_4, age_5_9: a.age_5_9, age_10_14: a.age_10_14, ...NO_CENTRES,
  }));
  childcare.areas = [...data.areas, ...without].filter(a => covered.has(a.lga)).map(withRates);

  childcare.councils = councils.map(c => {
    const { age_0_4, age_5_9, age_10_14, population_year } = population[c.lga];
    // The council figures only have ages 0-4 together, so 4-year-olds are estimated from their share in the Census
    const own = childcare.areas.filter(a => a.lga === c.lga);
    const sum = key => own.reduce((s, a) => s + (a[key] ?? 0), 0);
    const age_4 = Math.round(age_0_4 * sum('age_4') / sum('age_0_4'));
    return withRates({ ...c, age_4, age_0_4, age_5_9, age_10_14, population_year });
  });
}

const childcareCouncils = () => childcare.councils
  .filter(c => isSelectedLGA(c.lga)).sort((a, b) => a.lga.localeCompare(b.lga));

const childcareAreas = () => childcare.areas.filter(a =>
  isSelectedLGA(a.lga) && (state.selectedSA2s.size === 0 || state.selectedSA2s.has(a.sa2_code)));

/* ── Cards ───────────────────────────────────────────────────*/
function renderChildcareKPIs() {
  const byArea = state.selectedSA2s.size > 0;
  const rows   = byArea ? childcareAreas() : childcareCouncils();
  const sum    = key => rows.reduce((s, r) => s + (r[key] ?? 0), 0);
  const source = byArea ? 'ABS Census 2021' : `ABS population, ${populationYears(rows)}`;
  const schemes = sum('family_day_care');

  $('childcare-kpis').innerHTML = `
    <div class="stats-kpi-card purple">
      <div class="stats-kpi-label">Childcare centres</div>
      <div class="stats-kpi-value">${fmt(sum('centres'))}</div>
      <div class="stats-kpi-sub">${fmt(sum('daycare_centres'))} long day care · ${fmt(sum('kindy_centres'))} kindy · ${fmt(sum('school_centres'))} school age
        ${schemes ? `<br>plus ${schemes} family day care scheme${schemes !== 1 ? 's' : ''}` : ''}</div>
    </div>
    <div class="stats-kpi-card purple">
      <div class="stats-kpi-label">Long day care places per 100 children</div>
      <div class="stats-kpi-value">${fmt1(per100(sum('daycare_places'), sum('age_0_4')))}</div>
      <div class="stats-kpi-sub">${fmt(sum('daycare_places'))} places · ${fmt(sum('age_0_4'))} children aged 0–4<br>${source}</div>
    </div>
    <div class="stats-kpi-card purple">
      <div class="stats-kpi-label">Kindy places per 100 four-year-olds</div>
      <div class="stats-kpi-value">${fmt1(per100(sum('kindy_places'), sum('age_4')))}</div>
      <div class="stats-kpi-sub">${fmt(sum('kindy_places'))} places · ${byArea ? '' : 'about '}${fmt(sum('age_4'))} children aged 4<br>${source}</div>
    </div>
    <div class="stats-kpi-card teal">
      <div class="stats-kpi-label">School age places per 100 children</div>
      <div class="stats-kpi-value">${fmt1(per100(sum('school_places'), sum('age_5_14')))}</div>
      <div class="stats-kpi-sub">${fmt(sum('school_places'))} places · ${fmt(sum('age_5_14'))} children aged 5–14<br>${source}</div>
    </div>
    <div class="stats-kpi-card teal">
      <div class="stats-kpi-label">Rated above the national standard</div>
      <div class="stats-kpi-value">${sum('rated') ? `${pctOf(sum('exceeding'), sum('rated'))}%` : '—'}</div>
      <div class="stats-kpi-sub">${fmt(sum('exceeding'))} of ${fmt(sum('rated'))} rated centres
        <br>${fmt(sum('working_towards'))} still working towards it</div>
    </div>`;
}

/* ── Charts ──────────────────────────────────────────────────*/
function renderChildcarePlaces() {
  destroyChart('childcarePlaces');
  const rows = childcareCouncils();
  const bars = (label, key, color) => ({
    label, data: rows.map(r => r[key]), backgroundColor: color, borderRadius: 4, maxBarThickness: 28,
  });
  state.charts.childcarePlaces = new Chart($('chart-childcare-places').getContext('2d'), {
    type: 'bar',
    data: {
      labels: rows.map(r => r.lga),
      datasets: [
        bars('Long day care, per 100 children aged 0–4', 'daycare_ratio', C.purple),
        bars('Kindy, per 100 children aged 4', 'kindy_ratio', KINDY_COLOR),
        bars('School age, per 100 children aged 5–14', 'school_ratio', C.teal),
      ],
    },
    options: {
      responsive: true, maintainAspectRatio: false,
      interaction: { mode: 'index', intersect: false },
      plugins: {
        legend: { display: true },
        tooltip: { callbacks: { label: c => ` ${c.dataset.label}: ${fmt1(c.parsed.y)}` } },
      },
      scales: COUNCIL_SCALES,
    },
  });
}

// rows = [{ label, value, text, title }]. A full bar is the biggest value, or fullBar if that's more.
function barList(id, rows, color, empty, fullBar = 1) {
  const max = Math.max(...rows.map(r => r.value), fullBar);
  $(id).innerHTML = rows.map(r => `
    <div class="feat-row feat-wide" title="${r.title}">
      <span class="feat-label">${r.label}</span>
      <div class="feat-track"><div class="feat-fill" style="width:${(r.value / max) * 100}%;background:${color}"></div></div>
      <span class="feat-pct">${r.text}</span>
    </div>`).join('') || `<div class="stats-chart-sub">${empty}</div>`;
}

function renderChildcareRatings(id, pct, n, color) {
  const rows = childcareCouncils().filter(c => c.rated).sort((a, b) => b[pct] - a[pct]);
  barList(id, rows.map(c => ({
    label: c.lga, value: c[pct], text: `${c[pct]}%`, title: `${c.lga}: ${c[n]} of ${c.rated} rated centres`,
  })), color, 'No rated centres');
}

function renderChildcareAreaBars() {
  const rows = childcareAreas().filter(a => a.age_0_4 >= MIN_CHILDREN).sort((a, b) => a.daycare_ratio - b.daycare_ratio);
  const bars = list => list.map(a => ({
    label: a.sa2_name, value: a.daycare_ratio, text: fmt1(a.daycare_ratio),
    title: `${a.sa2_name}, ${a.lga}: ${fmt(a.daycare_places)} places, ${fmt(a.age_0_4)} children aged 0–4`,
  }));
  const show = Math.min(15, Math.ceil(rows.length / 2));  // so no area is in both lists
  const empty = `No areas with at least ${MIN_CHILDREN} children aged 0–4`;
  barList('childcare-fewest', bars(rows.slice(0, show)), C.purple, empty, 100);
  barList('childcare-most', bars(rows.slice(show).slice(-show).reverse()), C.teal, empty);
}

/* ── Table ───────────────────────────────────────────────────*/
const pctText = n => n == null ? '—' : `${n}%`;
const CHILDCARE_COLUMNS = [
  { key: 'sa2_name',       label: 'SA2 Area', cls: 'sa2-name-cell' },
  { key: 'lga',            label: 'Council',  cls: 'lga-cell' },
  { key: 'centres',        label: 'Centres',      show: n => fmt(n) },
  { key: 'age_0_4',        label: 'Children 0–4', show: n => fmt(n), group: 'Long day care' },
  { key: 'daycare_places', label: 'Places',       show: n => fmt(n), group: 'Long day care' },
  { key: 'daycare_ratio',  label: 'Per 100',      show: fmt1,        group: 'Long day care' },
  { key: 'age_4',          label: 'Children 4',   show: n => fmt(n), group: 'Kindy' },
  { key: 'kindy_places',   label: 'Places',       show: n => fmt(n), group: 'Kindy' },
  { key: 'kindy_ratio',    label: 'Per 100',      show: fmt1,        group: 'Kindy' },
  { key: 'age_5_14',       label: 'Children 5–14', show: n => fmt(n), group: 'School age care' },
  { key: 'school_places',  label: 'Places',       show: n => fmt(n), group: 'School age care' },
  { key: 'school_ratio',   label: 'Per 100',      show: fmt1,        group: 'School age care' },
  { key: 'pct_exceeding',  label: 'Above standard',  show: pctText,  group: 'Ratings' },
  { key: 'pct_working',    label: 'Working towards', show: pctText,  group: 'Ratings' },
];

// The row above the column names: one heading for each run of columns in the same group
function childcareGroupRow() {
  const runs = [];
  CHILDCARE_COLUMNS.forEach(({ group = '' }) => {
    if (runs.at(-1)?.group === group) runs.at(-1).span++;
    else runs.push({ group, span: 1 });
  });
  return `<tr class="stats-group-row">${runs.map(r =>
    `<th colspan="${r.span}"${r.group ? ' class="group-start"' : ''}>${r.group}</th>`).join('')}</tr>`;
}

const startsGroup = i => CHILDCARE_COLUMNS[i].group && CHILDCARE_COLUMNS[i].group !== CHILDCARE_COLUMNS[i - 1].group;

function renderChildcareTable() {
  const { sortCol, sortDir } = childcare;
  const dir  = sortDir === 'asc' ? 1 : -1;
  const rows = childcareAreas().sort((a, b) => {
    const x = a[sortCol], y = b[sortCol];
    if (x == null || y == null) return (x == null) - (y == null);  // unknown always last
    return dir * (typeof x === 'string' ? x.localeCompare(y) : x - y) || a.sa2_name.localeCompare(b.sa2_name);
  });

  $('childcare-table').innerHTML = !rows.length
    ? '<div style="padding:40px;text-align:center">No SA2 areas match your current filters.</div>'
    : `<div class="stats-table-scroll"><table class="stats-table stats-table-compact">
        <thead>${childcareGroupRow()}<tr>${CHILDCARE_COLUMNS.map((c, i) => `
          <th class="sortable${c.show ? ' num' : ''}${startsGroup(i) ? ' group-start' : ''}${sortCol === c.key ? ` sort-${sortDir}` : ''}" data-col="${c.key}">
            ${c.label} <span class="sort-icon"><span class="up"></span><span class="down"></span></span></th>`).join('')}</tr></thead>
        <tbody>${rows.map(r => `<tr>${CHILDCARE_COLUMNS.map((c, i) =>
          `<td class="${c.cls ?? 'num'}${startsGroup(i) ? ' group-start' : ''}">${c.show ? c.show(r[c.key]) : r[c.key]}</td>`).join('')}</tr>`).join('')}</tbody>
      </table></div>
      <div class="stats-table-footer">Showing ${rows.length} SA2 areas · children from ABS Census 2021</div>`;

  $('childcare-table').querySelectorAll('th[data-col]').forEach(th => th.addEventListener('click', () => {
    const col = th.dataset.col;
    childcare.sortDir = sortCol === col ? (sortDir === 'asc' ? 'desc' : 'asc')
      : ['sa2_name', 'lga'].includes(col) ? 'asc' : 'desc';
    childcare.sortCol = col;
    renderChildcareTable();
  }));
}

function renderChildcare() {
  const problem = !childcare.councils ? 'Could not load the childcare figures.'
    : !childcareCouncils().length ? 'Childcare figures only cover Queensland councils. Choose a Queensland council to see them.'
    : '';
  $('childcare-message').textContent = problem;
  $('childcare-message').style.display = problem ? '' : 'none';
  $('childcare-content').style.display = problem ? 'none' : '';
  if (problem) return;

  renderChildcareKPIs();
  renderChildcarePlaces();
  renderChildcareRatings('childcare-exceeding', 'pct_exceeding', 'exceeding', C.purple);
  renderChildcareRatings('childcare-working', 'pct_working', 'working_towards', C.teal);
  renderChildcareAreaBars();
  renderChildcareTable();
}
