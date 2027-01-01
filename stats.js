'use strict';

/* ── State ─────────────────────────────────────────────────── */
const TABS = ['playgrounds', 'childcare', 'events'];

const state = {
  tab:          TABS.find(t => location.hash === `#${t}`) ?? 'playgrounds',
  areas:        [],          // every SA2 area
  councils:     [],          // every council
  merged:       [],          // SA2 areas in the selected councils
  stories:      null,
  activeAges:   new Set(['0_4', '5_9', '10_14']),
  selectedLGAs: new Set(),   // empty = every council
  selectedSA2s: new Set(),   // empty = show all
  searchTerm:   '',
  sortCol:      null,
  sortDir:      'asc',
  charts:       {},
  lastFetched:  null,
};

/* ── Helpers ─────────────────────────────────────────────────*/
const $    = id => document.getElementById(id);
const fmt  = n  => n == null ? '—' : Number(n).toLocaleString('en-AU');
const fmtR = n  => (n == null || isNaN(n)) ? '—' : Number(n).toFixed(2);

function computeKids(row) {
  let n = 0;
  if (state.activeAges.has('0_4'))   n += row.age_0_4   ?? 0;
  if (state.activeAges.has('5_9'))   n += row.age_5_9   ?? 0;
  if (state.activeAges.has('10_14')) n += row.age_10_14 ?? 0;
  return n;
}

function calcRatio(pg, kids) {
  return kids > 0 ? (pg / kids) * 1000 : null;
}

function ageLabel() {
  const a = state.activeAges;
  if (a.size === 3) return '0–14';
  return [...['0_4','5_9','10_14']]
    .filter(x => a.has(x))
    .map(x => x.replace('_','–'))
    .join(', ');
}

/* ── Chart.js defaults ──────────────────────────────────────*/
Chart.defaults.font.family = "-apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif";
Chart.defaults.font.size   = 12;
Chart.defaults.color       = '#6b7280';
Chart.defaults.plugins.legend.labels.boxWidth = 12;

const SCALE_OPTS = {
  x: { grid: { color: '#f3f0ff' }, ticks: { maxRotation: 40, minRotation: 25, font: { size: 11 } } },
  y: { grid: { color: '#f3f0ff' }, beginAtZero: true },
};

// The council charts name every council instead of skipping some
const COUNCIL_SCALES = { ...SCALE_OPTS, x: { ...SCALE_OPTS.x, ticks: { ...SCALE_OPTS.x.ticks, autoSkip: false, maxRotation: 60 } } };

const C = {
  purple:  '#7b2cbf', purpleA: 'rgba(123,44,191,.18)',
  teal:    '#388697', tealA:   'rgba(56,134,151,.18)',
  green:   '#5aad7f', greenA:  'rgba(90,173,127,.18)',
  mint:    '#a9dbb8', mintA:   'rgba(169,219,184,.25)',
};

/* ── Data fetching ───────────────────────────────────────────*/
async function fetchJSON(url) {
  const r = await fetch(url);
  if (!r.ok) { const e = await r.json().catch(()=>({})); throw new Error(e.error || `HTTP ${r.status}`); }
  return r.json();
}

async function loadData() {
  const [stats, childcareStats, stories] = await Promise.all([
    fetchJSON('/api/playground-stats'),
    fetchJSON('/api/childcare-stats').catch(err => { console.error('[stats.js]', err); return null; }),
    fetchJSON('/api/story-times').catch(err => { console.error('[stats.js]', err); return null; }),
  ]);

  state.areas    = stats.areas;
  state.councils = stats.councils;
  state.stories  = stories;
  prepareChildcare(childcareStats);
  state.lastFetched = new Date();

  rebuildLGADropdown();
  selectAreas();
}

const pctOf = (n, checked) => checked > 0 ? Math.round((n / checked) * 100) : null;

const isSelectedLGA = lga => state.selectedLGAs.size === 0 || state.selectedLGAs.has(lga);

// Work out the rows for the selected councils
function selectAreas() {
  state.merged = state.areas
    .filter(a => isSelectedLGA(a.lga))
    .map(a => ({
      ...a,
      pct_shade:      pctOf(a.with_shade,      a.checked),
      pct_water:      pctOf(a.with_water_play, a.checked),
      pct_toilet:     pctOf(a.with_toilet,     a.checked),
      pct_fenced:     pctOf(a.fenced,          a.checked),
      pct_accessible: pctOf(a.accessible,      a.checked),
    }))
    .sort((a, b) => a.lga.localeCompare(b.lga) || a.sa2_name.localeCompare(b.sa2_name));
  recomputeRatios();
  rebuildSA2Dropdown();
}

function recomputeRatios() {
  state.merged.forEach(r => {
    r.kids  = computeKids(r);
    r.ratio = calcRatio(r.total_playgrounds, r.kids);
  });
}

/* ── Multi-select dropdowns (shared by councils and SA2 areas) ─*/

// Show the choices in the box: up to 2 tags, then "+N more". items = [[value, label], ...]
function showTags(prefix, allText, items, onRemove) {
  const trigger     = $(`${prefix}-trigger`);
  const placeholder = $(`${prefix}-placeholder`);
  const chevron     = trigger.querySelector('.chevron');
  const maxShow     = 2;

  trigger.querySelectorAll('.sa2-tag, .sa2-tag-count').forEach(el => el.remove());
  placeholder.textContent   = allText;
  placeholder.style.display = items.length ? 'none' : '';

  items.slice(0, maxShow).forEach(([value, label]) => {
    const tag = document.createElement('span');
    tag.className = 'sa2-tag';
    tag.innerHTML = `<span>${label}</span><button class="sa2-tag-remove" title="Remove">×</button>`;
    tag.querySelector('.sa2-tag-remove').addEventListener('click', e => {
      e.stopPropagation();
      onRemove(value);
    });
    trigger.insertBefore(tag, chevron);
  });

  if (items.length > maxShow) {
    const more = document.createElement('span');
    more.className = 'sa2-tag-count';
    more.textContent = `+${items.length - maxShow} more`;
    trigger.insertBefore(more, chevron);
  }
}

// Open and close the list
function initDropdown(prefix) {
  const trigger  = $(`${prefix}-trigger`);
  const dropdown = $(`${prefix}-dropdown`);

  trigger.addEventListener('click', () => {
    const open = dropdown.classList.toggle('open');
    trigger.classList.toggle('open', open);
    if (open) $(`${prefix}-search`)?.select();  // so typing replaces the last search
  });

  // Close on outside click
  document.addEventListener('click', e => {
    if (!$(`${prefix}-multiselect-wrap`).contains(e.target)) {
      dropdown.classList.remove('open');
      trigger.classList.remove('open');
    }
  });
}

/* ── Council dropdown ────────────────────────────────────────*/

// The childcare tab covers every Queensland council. The others cover the councils with playgrounds on the map.
const tabCouncils = () => (state.tab === 'childcare' && childcare.councils) || state.councils;

// After changing tabs: forget chosen councils that the new tab doesn't have, and list the right choices
function tabChanged() {
  const offered = new Set(tabCouncils().map(c => c.lga));
  state.selectedLGAs.forEach(lga => { if (!offered.has(lga)) state.selectedLGAs.delete(lga); });
  state.selectedSA2s.clear();
  $('lga-search').value = '';
  rebuildLGADropdown();
  selectAreas();
}

function rebuildLGADropdown() {
  const list = $('lga-options-list');
  const term = $('lga-search').value.trim().toLowerCase();
  list.innerHTML = tabCouncils().map(c => c.lga).filter(lga => lga.toLowerCase().includes(term)).sort().map(lga => {
    const on = state.selectedLGAs.has(lga);
    return `<label class="sa2-option${on ? ' selected' : ''}">
      <input type="checkbox" value="${lga}" ${on ? 'checked' : ''} />
      <span class="sa2-option-name">${lga}</span>
    </label>`;
  }).join('') || '<div class="sa2-no-results">No councils found</div>';

  list.querySelectorAll('input').forEach(cb => {
    cb.addEventListener('change', () => {
      if (cb.checked) state.selectedLGAs.add(cb.value);
      else            state.selectedLGAs.delete(cb.value);
      cb.closest('.sa2-option').classList.toggle('selected', cb.checked);
      councilsChanged();
    });
  });
  updateLGATrigger();
}

function updateLGATrigger() {
  showTags('lga', 'All councils', [...state.selectedLGAs].map(lga => [lga, lga]), lga => {
    state.selectedLGAs.delete(lga);
    rebuildLGADropdown();
    councilsChanged();
  });
}

function councilsChanged() {
  state.selectedSA2s.clear();   // the areas to choose from have changed
  updateLGATrigger();
  selectAreas();
  render();
}

function initLGADropdown() {
  initDropdown('lga');
  $('lga-search').addEventListener('input', rebuildLGADropdown);
  $('lga-clear-all').addEventListener('click', () => {
    state.selectedLGAs.clear();
    $('lga-search').value = '';
    rebuildLGADropdown();
    councilsChanged();
  });
}

/* ── SA2 multi-select dropdown ───────────────────────────────*/

// Every area the open tab covers, in the selected councils
function areaChoices() {
  return (state.tab === 'childcare' ? childcare.areas : state.areas)
    .filter(a => (a.lgas ?? [a.lga]).some(isSelectedLGA))
    .sort((a, b) => a.lga.localeCompare(b.lga) || a.sa2_name.localeCompare(b.sa2_name));
}

function areasChanged() {
  if (state.tab === 'childcare') { renderChildcare(); return; }
  renderKPIs();
  renderTable();
}

function rebuildSA2Dropdown() {
  const list = $('sa2-options-list');
  const term = ($('sa2-search')?.value ?? '').toLowerCase();

  // Filter options: match search term AND current LGA filter
  const options = areaChoices().filter(r =>
    (!term || r.sa2_name.toLowerCase().includes(term) || r.lga.toLowerCase().includes(term))
  );

  if (!options.length) {
    list.innerHTML = '<div class="sa2-no-results">No SA2 areas found</div>';
    return;
  }

  list.innerHTML = options.map(r => {
    const checked = state.selectedSA2s.size === 0 || state.selectedSA2s.has(r.sa2_code);
    const sel = state.selectedSA2s.has(r.sa2_code) ? ' selected' : '';
    return `<label class="sa2-option${sel}" data-code="${r.sa2_code}">
      <input type="checkbox" ${state.selectedSA2s.has(r.sa2_code) ? 'checked' : ''} data-code="${r.sa2_code}" />
      <span class="sa2-option-name">${r.sa2_name}</span>
      <span class="sa2-option-lga">${r.lga}</span>
    </label>`;
  }).join('');

  // Checkbox listeners
  list.querySelectorAll('input[type="checkbox"]').forEach(cb => {
    cb.addEventListener('change', () => {
      const code = cb.dataset.code;
      if (cb.checked) state.selectedSA2s.add(code);
      else            state.selectedSA2s.delete(code);
      cb.closest('.sa2-option').classList.toggle('selected', cb.checked);
      updateSA2Trigger();
      areasChanged();
    });
  });

  updateSA2Trigger();
}

function updateSA2Trigger() {
  const byCode = Object.fromEntries(areaChoices().map(r => [r.sa2_code, r.sa2_name]));
  showTags('sa2', 'All SA2 areas', [...state.selectedSA2s].map(code => [code, byCode[code] ?? code]), code => {
    state.selectedSA2s.delete(code);
    rebuildSA2Dropdown();
    areasChanged();
  });
}

function initSA2Dropdown() {
  initDropdown('sa2');

  $('sa2-search').addEventListener('input', () => rebuildSA2Dropdown());

  $('sa2-select-all').addEventListener('click', () => {
    const term = ($('sa2-search')?.value ?? '').toLowerCase();
    const visible = areaChoices().filter(r =>
      !term || r.sa2_name.toLowerCase().includes(term) || r.lga.toLowerCase().includes(term)
    );
    visible.forEach(r => state.selectedSA2s.add(r.sa2_code));
    rebuildSA2Dropdown();
    areasChanged();
  });

  $('sa2-clear-all').addEventListener('click', () => {
    state.selectedSA2s.clear();
    rebuildSA2Dropdown();
    areasChanged();
  });
}

/* ── Councils ────────────────────────────────────────────────*/
function selectedCouncils() {
  return state.councils
    .filter(c => isSelectedLGA(c.lga))
    .sort((a, b) => a.lga.localeCompare(b.lga));
}

function populationYears(councils) {
  return [...new Set(councils.map(c => c.population_year))].sort().reverse().join(' and ');
}

/* ── KPI cards ───────────────────────────────────────────────*/
function renderKPIs() {
  const el     = $('kpi-row');
  const active  = filteredRows();
  const lgaData = selectedCouncils();
  const sum = (rows, key) => rows.reduce((s, r) => s + (r[key] ?? 0), 0);

  // Council figures cover every child, including those in areas without a playground.
  // They can't be split by SA2, so a choice of areas uses the areas' own figures.
  const byArea    = state.selectedSA2s.size > 0;
  const totalPG   = sum(byArea ? active : lgaData, 'total_playgrounds');
  const totalKids = byArea ? sum(active, 'kids') : lgaData.reduce((s, c) => s + computeKids(c), 0);
  const ratio     = calcRatio(totalPG, totalKids);
  const bestSA2   = [...active].filter(r => r.ratio != null && r.kids > 50)
                               .sort((a, b) => (b.ratio ?? 0) - (a.ratio ?? 0))[0];

  const featureRows = byArea ? active : lgaData;
  const checked = sum(featureRows, 'checked');
  const share   = key => checked ? `${Math.round(sum(featureRows, key) / checked * 100)}%` : '—';

  el.innerHTML = `
    <div class="stats-kpi-card purple">
      <div class="stats-kpi-label">Council playgrounds</div>
      <div class="stats-kpi-value">${fmt(totalPG)}</div>
      <div class="stats-kpi-sub">across ${active.length} SA2 area${active.length !== 1 ? 's' : ''}</div>
    </div>
    <div class="stats-kpi-card teal">
      <div class="stats-kpi-label">Children aged ${ageLabel()}</div>
      <div class="stats-kpi-value">${totalKids >= 1000 ? (totalKids/1000).toFixed(1)+'k' : fmt(totalKids)}</div>
      <div class="stats-kpi-sub">${byArea ? 'ABS Census 2021' : `ABS population, ${populationYears(lgaData)}`}</div>
    </div>
    <div class="stats-kpi-card purple">
      <div class="stats-kpi-label">Playgrounds per 1,000 children</div>
      <div class="stats-kpi-value">${fmtR(ratio)}</div>
      <div class="stats-kpi-sub">ages ${ageLabel()} · best: ${bestSA2?.sa2_name ?? '—'}</div>
    </div>
    <div class="stats-kpi-card teal">
      <div class="stats-kpi-label">Feature coverage</div>
      <div class="stats-kpi-value">${share('with_shade')}</div>
      <div class="stats-kpi-sub">
        shaded &nbsp;·&nbsp; ${share('with_toilet')} toilet
        &nbsp;·&nbsp; ${share('fenced')} fenced
        &nbsp;·&nbsp; ${share('accessible')} accessible
        <br>checked so far: ${checkedOf(checked, totalPG)}
      </div>
    </div>
  `;
}

/* ── Table ───────────────────────────────────────────────────*/

// Column definitions — used for both header rendering and sort logic
const COLUMNS = [
  { key: 'sa2_name',          label: 'SA2 Area',          cls: 'sa2-name-cell', num: false },
  { key: 'lga',               label: 'Council',            cls: 'lga-cell',      num: false },
  { key: 'total_playgrounds', label: 'Playgrounds',        cls: 'num',           num: true  },
  { key: '_age_0_4',          label: 'Pop 0–4',           cls: 'num pop-cell',  num: true, ageGate: '0_4'   },
  { key: '_age_5_9',          label: 'Pop 5–9',           cls: 'num pop-cell',  num: true, ageGate: '5_9'   },
  { key: '_age_10_14',        label: 'Pop 10–14',         cls: 'num pop-cell',  num: true, ageGate: '10_14' },
  { key: 'kids',              label: `Children`,           cls: 'num',           num: true  },
  { key: 'ratio',             label: 'Per 1k children',   cls: 'num',           num: true, special: 'ratio' },
  { key: 'checked',           label: 'Checked',            cls: 'num',           num: true  },
  { key: 'pct_shade',         label: 'Shade',              cls: 'num',           num: true  },
  { key: 'pct_water',         label: 'Water',              cls: 'num',           num: true  },
  { key: 'pct_toilet',        label: 'Toilet',             cls: 'num',           num: true  },
  { key: 'pct_fenced',        label: 'Fenced',             cls: 'num',           num: true  },
  { key: 'pct_accessible',    label: 'Access',             cls: 'num',           num: true  },
];

function visibleColumns() {
  return COLUMNS.filter(c => !c.ageGate || state.activeAges.has(c.ageGate));
}

function filteredRows() {
  let rows = state.merged;

  // SA2 multi-select filter (only if specific SA2s chosen)
  if (state.selectedSA2s.size > 0) {
    rows = rows.filter(r => state.selectedSA2s.has(r.sa2_code));
  }

  // Text search
  const term = state.searchTerm.toLowerCase();
  if (term) {
    rows = rows.filter(r =>
      r.sa2_name.toLowerCase().includes(term) ||
      r.lga.toLowerCase().includes(term) ||
      (r.sa3_name ?? '').toLowerCase().includes(term)
    );
  }

  return rows;
}

function sortedRows(rows) {
  if (!state.sortCol) return rows;
  const col = state.sortCol;
  const dir = state.sortDir === 'asc' ? 1 : -1;

  return [...rows].sort((a, b) => {
    let av = col.startsWith('_age') ? a[col.slice(1)] : a[col];
    let bv = col.startsWith('_age') ? b[col.slice(1)] : b[col];
    if (av == null) av = -Infinity;
    if (bv == null) bv = -Infinity;
    if (typeof av === 'string') return dir * av.localeCompare(bv);
    return dir * (av - bv);
  });
}

function renderTable() {
  const wrap = $('table-wrap');
  const cols = visibleColumns();
  const rows = sortedRows(filteredRows());
  const maxRatio = Math.max(...rows.filter(r => r.kids > 50).map(r => r.ratio ?? 0), 0.01);  // a few areas have almost no children

  if (!rows.length) {
    wrap.innerHTML = `<div style="padding:40px;text-align:center;color:var(--text-tertiary);font-size:var(--font-size-sm)">
      No SA2 areas match your current filters.</div>`;
    return;
  }

  // Build header
  const thHtml = cols.map(c => {
    const sortCls = state.sortCol === c.key
      ? (state.sortDir === 'asc' ? ' sort-asc' : ' sort-desc') : '';
    const numCls  = c.num ? ' num' : '';
    const popCls  = c.ageGate ? ' pop-header' : '';
    return `<th class="sortable${numCls}${popCls}${sortCls}" data-col="${c.key}">
      ${c.key === 'kids' ? `Children (${ageLabel()})` : c.label}
      <span class="sort-icon"><span class="up"></span><span class="down"></span></span>
    </th>`;
  }).join('');

  // Build rows
  const tbodyHtml = rows.map(r => {
    const tds = cols.map(c => {
      if (c.special === 'ratio') {
        const rat    = r.ratio ?? 0;
        const barPct = Math.min(Math.round((rat / maxRatio) * 100), 100);
        const cls    = rat >= maxRatio * 0.66 ? 'ratio-high' : rat >= maxRatio * 0.33 ? 'ratio-mid' : 'ratio-low';
        const val    = r.age_0_4 == null ? '<span class="stats-no-data">—</span>' : fmtR(rat);
        return `<td class="num"><div class="ratio-cell-wrap ${cls}">
          <span>${val}</span>
          <div class="ratio-bar-bg"><div class="ratio-bar-fill" style="width:${barPct}%"></div></div>
        </div></td>`;
      }
      if (c.ageGate) {
        const val = r[c.key.slice(1)]; // strip leading _
        return `<td class="num pop-cell">${val == null ? '<span class="stats-no-data">—</span>' : fmt(val)}</td>`;
      }
      if (c.key === 'kids') {
        return `<td class="num">${r.age_0_4 == null ? '<span class="stats-no-data">—</span>' : fmt(r.kids)}</td>`;
      }
      // Percentage columns
      if (c.key.startsWith('pct_')) {
        return `<td class="num">${r[c.key] == null ? '<span class="stats-no-data">—</span>' : r[c.key] + '%'}</td>`;
      }
      return `<td class="${c.cls}">${r[c.key] ?? '—'}</td>`;
    }).join('');

    return `<tr>${tds}</tr>`;
  }).join('');

  wrap.innerHTML = `
    <div class="stats-table-scroll">
      <table class="stats-table stats-table-compact">
        <thead><tr>${thHtml}</tr></thead>
        <tbody>${tbodyHtml}</tbody>
      </table>
    </div>
    <div class="stats-table-footer">
      Showing ${rows.length} of ${state.merged.length} SA2 areas
      ${state.selectedLGAs.size ? ` · ${[...state.selectedLGAs].sort().join(', ')}` : ''}
      ${state.selectedSA2s.size > 0 ? ` · ${state.selectedSA2s.size} SA2 selected` : ''}
      ${state.searchTerm ? ` · filtered by "${state.searchTerm}"` : ''}
    </div>
  `;

  // Sort listeners on headers
  wrap.querySelectorAll('thead th[data-col]').forEach(th => {
    th.addEventListener('click', () => {
      const col = th.dataset.col;
      if (state.sortCol === col) {
        state.sortDir = state.sortDir === 'asc' ? 'desc' : 'asc';
      } else {
        state.sortCol = col;
        state.sortDir = 'desc'; // default: highest first for numeric cols
      }
      renderTable();
    });
  });
}

/* ── Charts ──────────────────────────────────────────────────*/
function destroyChart(key) {
  if (state.charts[key]) { state.charts[key].destroy(); delete state.charts[key]; }
}

function renderRatioChart() {
  destroyChart('ratio');
  const data = [...state.merged]
    .filter(r => r.kids > 50 && r.ratio != null)
    .sort((a, b) => (b.ratio ?? 0) - (a.ratio ?? 0))
    .slice(0, 30);

  state.charts.ratio = new Chart($('chart-ratio').getContext('2d'), {
    type: 'bar',
    data: {
      labels: data.map(r => r.sa2_name),
      datasets: [{
        label: `Playgrounds per 1,000 children (${ageLabel()})`,
        data:  data.map(r => r.ratio),
        backgroundColor: C.purpleA,
        borderColor:     C.purple,
        borderWidth: 1.5, borderRadius: 4,
      }],
    },
    options: {
      responsive: true, maintainAspectRatio: false,
      plugins: {
        legend: { display: false },
        tooltip: { callbacks: { label: c => ` ${c.parsed.y.toFixed(2)} per 1,000 children` } },
      },
      scales: SCALE_OPTS,
    },
  });
}

function renderPopulationChart() {
  destroyChart('population');
  const lgas = selectedCouncils();
  $('population-sub').textContent = `ABS population, ${populationYears(lgas)} · toggle age bands above`;
  state.charts.population = new Chart($('chart-population').getContext('2d'), {
    type: 'bar',
    data: {
      labels: lgas.map(r => r.lga),
      datasets: [
        { label: '0–4',   data: lgas.map(r => r.age_0_4),   backgroundColor: C.purpleA, borderColor: C.purple, borderWidth:1.5, borderRadius:4, hidden: !state.activeAges.has('0_4')   },
        { label: '5–9',   data: lgas.map(r => r.age_5_9),   backgroundColor: C.tealA,   borderColor: C.teal,   borderWidth:1.5, borderRadius:4, hidden: !state.activeAges.has('5_9')   },
        { label: '10–14', data: lgas.map(r => r.age_10_14), backgroundColor: C.greenA,  borderColor: C.green,  borderWidth:1.5, borderRadius:4, hidden: !state.activeAges.has('10_14') },
      ],
    },
    options: {
      responsive: true, maintainAspectRatio: false,
      plugins: { legend: { display: true }, tooltip: { mode: 'index', intersect: false } },
      scales: COUNCIL_SCALES,
    },
  });
}

function renderLGARatioChart() {
  destroyChart('lgaRatio');
  const lgas = selectedCouncils();
  state.charts.lgaRatio = new Chart($('chart-lga-ratio').getContext('2d'), {
    type: 'bar',
    data: {
      labels: lgas.map(r => r.lga),
      datasets: [{
        label: `Playgrounds per 1,000 children (${ageLabel()})`,
        data:  lgas.map(r => calcRatio(r.total_playgrounds, computeKids(r))),
        backgroundColor: C.tealA,
        borderColor:     C.teal,
        borderWidth: 1.5, borderRadius: 4,
      }],
    },
    options: {
      responsive: true, maintainAspectRatio: false,
      plugins: {
        legend: { display: false },
        tooltip: { callbacks: { label: c => ` ${(c.parsed.y ?? 0).toFixed(2)} per 1,000 children` } },
      },
      scales: COUNCIL_SCALES,
    },
  });
}

const MIN_CHECKED = 10;  // with fewer checked playgrounds than this, a percentage says very little

function renderFeatureBars(containerId, key, color) {
  const sorted = selectedCouncils().filter(c => c.checked >= MIN_CHECKED).map(c => ({
    label: c.lga,
    pct: pctOf(c[key], c.checked),
  })).sort((a, b) => b.pct - a.pct);

  $(containerId).innerHTML = sorted.map(r => `
    <div class="feat-row">
      <span class="feat-label" title="${r.label}">${r.label}</span>
      <div class="feat-track">
        <div class="feat-fill" style="width:${r.pct}%;background:${color}"></div>
      </div>
      <span class="feat-pct">${r.pct}%</span>
    </div>`).join('') || '<div class="stats-chart-sub">Not enough playgrounds checked yet</div>';
}

// e.g. "69 of 76 (91%)"
const checkedOf = (checked, total) => `${fmt(checked)} of ${fmt(total)} (${pctOf(checked, total) ?? 0}%)`;

function renderFeatureNote() {
  const councils = selectedCouncils();
  const total    = councils.reduce((s, c) => s + c.total_playgrounds, 0);
  const checked  = councils.reduce((s, c) => s + c.checked, 0);
  const few = councils.filter(c => c.checked < MIN_CHECKED).map(c => `${c.lga} (${c.checked})`);

  let note = `Council playgrounds checked so far: ${checkedOf(checked, total)}, with ${fmt(total - checked)} still to check.`;
  if (councils.length > 1 && councils.length <= 5) {
    note += ` ${councils.map(c => `${c.lga}: ${checkedOf(c.checked, c.total_playgrounds)}`).join('; ')}.`;
  }
  note += ' The percentages below only use checked playgrounds.';
  if (few.length) note += ` Left out because fewer than ${MIN_CHECKED} are checked: ${few.join(', ')}.`;
  $('feature-note').textContent = note;
}

/* ── Story and rhyme times ───────────────────────────────────*/
const STORY_KINDS = [
  { key: 'baby',    label: 'Baby rhyme time',        color: C.purple },
  { key: 'toddler', label: 'Toddler time',           color: C.teal },
  { key: 'story',   label: 'Library story time',     color: C.green },
  { key: 'park',    label: 'Story time in the park', color: C.mint },
];

function renderStories() {
  destroyChart('stories');
  const all  = state.stories?.data ?? [];
  const rows = all.filter(r => isSelectedLGA(r.lga));
  $('story-chart-wrap').style.display = rows.length ? '' : 'none';
  if (!rows.length) {
    $('story-sub').textContent = all.length
      ? `Only ${all.map(r => r.lga).join(', ')} can be compared. Choose one of them to see its sessions.`
      : state.stories
      ? 'Libraries are on a break, so there are no full weeks to compare yet.'
      : 'Could not load the sessions.';
    $('story-table').innerHTML = '';
    return;
  }

  const day = iso => new Date(iso + 'T00:00:00').toLocaleDateString('en-AU', { day: 'numeric', month: 'long', year: 'numeric' });
  $('story-sub').textContent = `Average week, ${day(state.stories.from)} to ${day(state.stories.to)}`;

  const per1k = (r, n) => calcRatio(n, r.age_0_4);
  const library = r => r.baby + r.toddler + r.story;

  state.charts.stories = new Chart($('chart-stories').getContext('2d'), {
    type: 'bar',
    data: {
      labels: rows.map(r => r.lga),
      datasets: STORY_KINDS.map(k => ({
        label: k.label, data: rows.map(r => per1k(r, r[k.key])), backgroundColor: k.color, maxBarThickness: 90,
      })),
    },
    options: {
      responsive: true, maintainAspectRatio: false,
      plugins: {
        legend: { display: true },
        tooltip: { callbacks: { label: c => ` ${c.dataset.label}: ${(c.parsed.y ?? 0).toFixed(2)} a week per 1,000 children` } },
      },
      scales: {
        x: { ...SCALE_OPTS.x, stacked: true, ticks: { font: { size: 11 } } },
        y: { ...SCALE_OPTS.y, stacked: true },
      },
    },
  });

  $('story-table').innerHTML = `
    <div class="stats-table-scroll">
      <table class="stats-table">
        <thead><tr>
          <th>Council</th><th class="num">Children 0–4</th>
          ${STORY_KINDS.map(k => `<th class="num">${k.label}</th>`).join('')}
          <th class="num">Library sessions per 1,000</th><th class="num">All sessions per 1,000</th>
        </tr></thead>
        <tbody>${rows.map(r => `<tr>
          <td style="white-space:nowrap">${r.lga}</td><td class="num">${fmt(r.age_0_4)}</td>
          ${STORY_KINDS.map(k => `<td class="num">${fmt(r[k.key])}</td>`).join('')}
          <td class="num">${fmtR(per1k(r, library(r)))}</td><td class="num">${fmtR(per1k(r, library(r) + r.park))}</td>
        </tr>`).join('')}</tbody>
      </table>
    </div>`;
}

function renderAllCharts() {
  renderRatioChart();
  renderPopulationChart();
  renderLGARatioChart();
  renderFeatureBars('feature-shade-bars',  'with_shade',      C.purple);
  renderFeatureBars('feature-water-bars',  'with_water_play', C.teal);
  renderFeatureBars('feature-toilet-bars', 'with_toilet',     C.teal);
  renderFeatureBars('feature-fenced-bars', 'fenced',          C.green);
  renderFeatureBars('feature-access-bars', 'accessible',      C.green);
  renderFeatureNote();
}

/* ── Full render ─────────────────────────────────────────────*/
// Only the open tab is drawn, because charts can't size themselves while hidden
function render() {
  TABS.forEach(t => {
    $(`panel-${t}`).hidden = t !== state.tab;
    $(`tab-${t}`).setAttribute('aria-selected', t === state.tab);
  });
  document.querySelectorAll('[data-for]').forEach(el => {
    el.style.display = el.dataset.for.split(' ').includes(state.tab) ? '' : 'none';
  });
  if (!state.lastFetched) return;

  if (state.tab === 'childcare')   renderChildcare();
  else if (state.tab === 'events') renderStories();
  else { renderKPIs(); renderTable(); renderAllCharts(); }
  if (state.lastFetched) {
    $('last-updated').textContent =
      `Loaded ${state.lastFetched.toLocaleTimeString('en-AU')}`;
  }
}

/* ── Init ────────────────────────────────────────────────────*/
async function init() {
  $('kpi-row').innerHTML    = '<div class="stats-loading" style="grid-column:1/-1"><div class="stats-spinner"></div><span>Loading…</span></div>';
  $('table-wrap').innerHTML = '<div class="stats-loading"><div class="stats-spinner"></div></div>';
  try {
    await loadData();
    render();
  } catch (err) {
    console.error('[stats.js]', err);
    $('kpi-row').innerHTML = `<div class="stats-error" style="grid-column:1/-1">Failed to load: ${err.message}</div>`;
  }
}

/* ── Event listeners ─────────────────────────────────────────*/
$('refresh-btn').addEventListener('click', init);

document.querySelectorAll('.stats-tab').forEach(btn => {
  btn.addEventListener('click', () => {
    state.tab = btn.dataset.tab;
    history.replaceState(null, '', `#${state.tab}`);  // so a tab can be linked to
    if (state.lastFetched) tabChanged();
    render();
  });
});

// table-search is now hidden; SA2 multiselect is the primary filter
const _ts = $('table-search');
if (_ts && _ts.type !== 'hidden') {
  _ts.addEventListener('input', e => {
    state.searchTerm = e.target.value.trim();
    renderTable();
  });
}

document.querySelectorAll('.stats-age-btn').forEach(btn => {
  btn.addEventListener('click', () => {
    const age = btn.dataset.age;
    if (state.activeAges.has(age)) {
      if (state.activeAges.size === 1) return;
      state.activeAges.delete(age);
      btn.classList.remove('active');
    } else {
      state.activeAges.add(age);
      btn.classList.add('active');
    }
    recomputeRatios();
    render();
  });
});

/* ── Boot ────────────────────────────────────────────────────*/
initLGADropdown();
initSA2Dropdown();
render();  // show the right tab while the figures load
init();
