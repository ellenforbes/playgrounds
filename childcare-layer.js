// ===================================================================
// childcare-layer.js
// Childcare centres (ACECQA QLD) layer for Playground Finder map
// Depends on: script.js (supabaseClient, map, switchFilterTab,
//             activeFilterTab, updateTopicCount)
// ===================================================================

// ── Constants ────────────────────────────────────────────────────────────────

const QA_LABELS = [
    { short: 'QA1', full: 'Educational Program & Practice' },
    { short: 'QA2', full: "Children's Health & Safety" },
    { short: 'QA3', full: 'Physical Environment' },
    { short: 'QA4', full: 'Staffing Arrangements' },
    { short: 'QA5', full: 'Relationships with Children' },
    { short: 'QA6', full: 'Collaborative Partnerships with Families' },
    { short: 'QA7', full: 'Governance & Leadership' },
];

const QA_FIELDS = [
    'quality_area_1_rating', 'quality_area_2_rating', 'quality_area_3_rating',
    'quality_area_4_rating', 'quality_area_5_rating', 'quality_area_6_rating',
    'quality_area_7_rating',
];

const CHILDCARE_SERVICE_LABELS = {
    long_day_care:                           'Long Day Care',
    preschool_kindergarten_part_of_school:   'Preschool / Kindergarten (Part of School)',
    preschool_kindergarten_stand_alone:      'Preschool / Kindergarten (Stand Alone)',
    outside_school_hours_care_after_school:  'After School Care',
    outside_school_hours_care_before_school: 'Before School Care',
    outside_school_hours_care_vacation_care: 'Vacation Care',
};

const CHILDCARE_SERVICE_ICONS = {
    long_day_care:                           '🏫',
    preschool_kindergarten_part_of_school:   '🎓',
    preschool_kindergarten_stand_alone:      '🎓',
    outside_school_hours_care_after_school:  '🌇',
    outside_school_hours_care_before_school: '🌅',
    outside_school_hours_care_vacation_care: '☀️',
};

// ── State ─────────────────────────────────────────────────────────────────────

let childcareLayerGroup   = null;
let childcareMarkers      = new Map();     // service_approval_number -> marker on the map
let childcareRefreshWaiting = false;       // a refresh is held back while pins are fanned out
let childcareVisible      = false;
let childcareAllLoaded    = [];
let childcareLoadedBounds = new Set();
let childcareIsLoading    = false;
let childcareMovedWhileLoading = false;    // the map moved during a load, so load again afterwards
let childcareScoreSlider  = null;
let childcareServiceFilters = new Set();   // empty Set = "show all"
let freeKindyIds          = null;          // centres on the Free Kindy Finder; null if the list can't be loaded
let extraKindies          = [];            // state school kindies on the finder but not in the national register

// ── Score helpers ─────────────────────────────────────────────────────────────

function getChildcareColor(score) {
    if (score === 0 || score === null || score === undefined) return '#6b7280'; // grey
    if (score <=  7) return '#dc2626'; // red
    if (score <= 13) return '#ea580c'; // orange
    if (score <= 18) return '#eab308'; // yellow
    return '#16a34a';                  // green
}

function isYes(val) {
    const v = (val || '').toString().trim().toLowerCase();
    return v === 'yes' || v === '1' || v === 'true';
}

// Kindies that offer longer hours are registered as long day care too. They are the ones approved only
// for children from 3 or older, so not daycares that run a kindergarten program. api/childcare-stats.js uses the same rule and list.
// These are confirmed kindies that the starting age misses (none given, or from 2 and a half).
const KNOWN_EXTENDED_HOURS_KINDIES = [
    'SE-00002038',  // Westside Christian College Kindergarten
    'SE-00000060',  // Citipointe Kindergarten
    'SE-00002221',  // Bethania Lutheran Kindergarten
    'SE-00000022',  // Flourish Kinder
];

// The youngest age in "approved to provide education and care to children from 36 months ...", in months.
// Some approvals give an age for each building, so every age is read. Null if none is given.
function startingAge(conditions) {
    const ages = [...String(conditions ?? '').matchAll(/children (?:aged )?from (birth|\w+ weeks|(\d+(?:\.\d+)?) (month|year))/gi)]
        .map(([, , number, unit]) => number ? Number(number) * (unit.toLowerCase() === 'year' ? 12 : 1) : 0);
    return ages.length ? Math.min(...ages) : null;
}

function isExtendedHoursKindy(centre) {
    if (!isYes(centre.long_day_care)) return false;
    if (KNOWN_EXTENDED_HOURS_KINDIES.includes(centre.service_approval_number)) return true;
    return startingAge(centre.conditions_on_approval) >= 36;
}

// The three types of kindy, worked out from the register and the Free Kindy list. The keys are also the tick box values in index.html.
const KINDY_TYPES = {
    standalone_kindy:     ['🎓', 'Standalone kindy, no extended hours'],
    extended_hours_kindy: ['🎓', 'Standalone kindy, extended hours'],
    daycare_kindy:        ['🎓', 'Kindergarten program'],
};

// The services a centre offers, for both its pop-up and the filters. Each centre is at most one type of kindy.
function childcareServices(centre) {
    const services = Object.keys(CHILDCARE_SERVICE_LABELS).filter(key => isYes(centre[key]));
    const others   = services.filter(key => key !== 'long_day_care' && !key.startsWith('preschool_'));
    const ticked   = services.some(key => key.startsWith('preschool_'));

    if (isExtendedHoursKindy(centre)) return ['extended_hours_kindy', ...others];
    if (!services.includes('long_day_care')) return [...(ticked ? ['standalone_kindy'] : []), ...others];

    const runsKindy = ticked || freeKindyIds?.has(centre.service_approval_number);
    return ['long_day_care', ...(runsKindy ? ['daycare_kindy'] : []), ...others];
}

// A line under the services: what we can't be sure of about a centre's kindy
function kindyNote(centre, services) {
    if (services.includes('standalone_kindy') || services.includes('extended_hours_kindy')) {
        const atSchool = isYes(centre.preschool_kindergarten_part_of_school) ? 'Part of a school. ' : '';
        return `${atSchool}Check the hours with the kindy.`;
    }
    if (freeKindyIds && services.includes('long_day_care') && !services.includes('daycare_kindy')) {
        return 'Kindergarten program: not listed, so check with the centre.';
    }
    return '';
}

// Loads the Free Kindy list once. Without it, daycares are labelled from the national register alone.
let freeKindyLoading = null;
function loadFreeKindy() {
    freeKindyLoading ??= (async () => {
        const [{ data, error }, { data: links }] = await Promise.all([
            supabaseClient.from('childcare_free_kindy')
                .select('centre_id,finder_name,address,suburb,postcode,latitude,longitude,website').limit(10000),
            supabaseClient.from('childcare_urls')
                .select('service_approval_number,url').like('service_approval_number', 'FK-%'),
        ]);
        if (error || !data.length) {
            console.warn('Free Kindy list not available:', error?.message ?? 'empty');
            return;
        }
        freeKindyIds = new Set(data.map(k => k.centre_id));
        // The school's own page, where there is one. The finder only has a general page for these kindies.
        const schoolLinks = new Map((links ?? []).map(l => [l.service_approval_number, l.url]));
        extraKindies = data.filter(k => k.latitude && k.longitude).map(k => ({
            service_approval_number: k.centre_id, service_name: k.finder_name, service_address: k.address,
            suburb: k.suburb, postcode: k.postcode, latitude: k.latitude, longitude: k.longitude,
            url: schoolLinks.get(k.centre_id) || k.website,
            preschool_kindergarten_part_of_school: 'Yes', not_in_register: true,
        }));
    })();
    return freeKindyLoading;
}

// ── Triangle marker ────────────────────────────────────────────────────────────

function createChildcareIcon(color) {
    return L.divIcon({
        html: `<div style="width:22px;height:22px;">
                 <svg viewBox="0 0 22 22" width="22" height="22"
                      style="filter:drop-shadow(0 2px 3px rgba(0,0,0,0.35));">
                   <polygon points="11,2 21,20 1,20"
                            fill="${color}" stroke="#ffffff" stroke-width="1.8"/>
                 </svg>
               </div>`,
        className:  'childcare-triangle-marker',
        iconSize:   [22, 22],
        iconAnchor: [11, 20],   // tip of triangle sits on the location
    });
}

// A group of centres: a pale triangle with the number of centres, outlined in the
// colour of the highest score. Bigger groups get a bigger triangle.
function createChildcareClusterIcon(cluster) {
    const best = Math.max(...cluster.getAllChildMarkers().map(m => m.childcareData.score ?? 0));
    const count  = cluster.getChildCount();
    const width  = count < 10 ? 34 : count < 100 ? 42 : count < 1000 ? 52 : 62;
    const height = Math.round(width * 32 / 34);
    return L.divIcon({
        html: `<svg viewBox="0 0 34 32" width="${width}" height="${height}"
                    style="filter:drop-shadow(0 2px 3px rgba(0,0,0,0.35));">
                 <polygon points="17,2 32,30 2,30" fill="#ffffff"
                          stroke="${getChildcareColor(best)}" stroke-width="3" stroke-linejoin="round"/>
                 <text x="17" y="26" text-anchor="middle" font-size="${count < 100 ? 12 : count < 1000 ? 10 : 8.5}" font-weight="700"
                       fill="#1f2937">${count}</text>
               </svg>`,
        className:  'childcare-triangle-marker',
        iconSize:   [width, height],
        iconAnchor: [width / 2, Math.round(height * 30 / 32)],
    });
}

// ── Popup content ─────────────────────────────────────────────────────────────

function createChildcarePopup(centre) {
    const id      = (centre.service_approval_number || '').replace(/[^a-zA-Z0-9]/g, '_');
    const score   = centre.score ?? 0;
    const color   = getChildcareColor(score);
    const address = [centre.service_address, centre.suburb, centre.postcode]
                        .filter(Boolean).join(', ');

    const mapsLink = (centre.latitude && centre.longitude)
        ? `<a href="https://www.google.com/maps?q=${centre.latitude},${centre.longitude}"
              target="_blank" rel="noopener noreferrer"
              style="text-decoration:none;margin-left:4px;" title="Open in Google Maps">📍</a>`
        : '';

    const title = centre.url
        ? `<a href="${centre.url}" target="_blank" rel="noopener noreferrer"
              style="text-decoration:none;color:inherit;">${centre.service_name || 'Childcare Centre'} 🔗</a>`
        : (centre.service_name || 'Childcare Centre');

    // QA breakdown rows (shown in hover tooltip)
    const qaRows = QA_LABELS.map(({ short, full }, i) => {
        const rating = centre[QA_FIELDS[i]] || '—';
        // Pick a subtle indicator colour per rating
        const ratingColor =
            rating === 'Excellent'                   ? '#16a34a' :
            rating === 'Exceeding NQS'               ? '#65a30d' :
            rating === 'Meeting NQS'                 ? '#0284c7' :
            rating === 'Working Towards NQS'         ? '#ea580c' :
            rating === 'Significant Improvement Required' ? '#dc2626' : '#6b7280';

        return `<div style="display:flex;justify-content:space-between;align-items:baseline;
                            padding:3px 0;border-bottom:1px solid #f3f4f6;font-size:0.73rem;gap:8px;">
                  <span style="color:#374151;white-space:nowrap;font-weight:600;">${short}</span>
                  <span style="color:${ratingColor};text-align:right;">${rating}</span>
                </div>`;
    }).join('');

    // Services offered
    const services = childcareServices(centre);
    const note = kindyNote(centre, services);
    const serviceItems = services
        .map(key => {
            const [icon, label] = KINDY_TYPES[key] ?? [CHILDCARE_SERVICE_ICONS[key], CHILDCARE_SERVICE_LABELS[key]];
            return `<div style="padding:2px 0;font-size:0.82rem;">${icon} ${label}</div>`;
        })
        .join('') + (note ? `<div style="padding-top:3px;font-size:0.75rem;color:#6b7280;">${note}</div>` : '');

    // Family day care is registered at the scheme's address, not where children are cared for
    const familyDayCareNote = centre.service_type === 'Family Day Care'
        ? `<div style="margin-top:8px;padding:8px 10px;background:#fffbeb;border-left:3px solid #f59e0b;
                       border-radius:4px;font-size:0.82rem;line-height:1.4;color:#374151;">
             🏠 <strong>Family day care scheme office.</strong>
             Care is usually in educators' homes. Contact the scheme for locations near you.
           </div>`
        : '';

    const closedNote = isYes(centre.temporarily_closed)
        ? `<div style="margin-top:8px;padding:8px 10px;background:#fef2f2;border-left:3px solid #dc2626;
                       border-radius:4px;font-size:0.82rem;line-height:1.4;color:#374151;">
             ⛔ <strong>Temporarily closed</strong>, according to the national childcare register.
           </div>`
        : '';

    const notInRegisterNote = centre.not_in_register
        ? `<div style="margin-top:8px;padding:8px 10px;background:#eff6ff;border-left:3px solid #2563eb;
                       border-radius:4px;font-size:0.82rem;line-height:1.4;color:#374151;">
             ℹ️ <strong>Not from ACECQA.</strong> This state school kindy is listed on the Queensland Government's
             Free Kindy Finder, but not in the national childcare register, so it has no rating here.
           </div>`
        : '';

    return `
<div style="font-family:system-ui,-apple-system,sans-serif;min-width:290px;max-width:340px;padding:12px;">

  <!-- Header -->
  <div style="margin-bottom:10px;">
    <h3 style="font-weight:700;font-size:1rem;margin:0 0 4px;line-height:1.3;">${title}${mapsLink}</h3>
    <div style="color:#6b7280;font-size:0.82rem;font-style:italic;">${address}</div>
    ${centre.number_of_approved_places
        ? `<div style="margin-top:4px;font-size:0.82rem;">👶 <strong>${centre.number_of_approved_places}</strong> approved places</div>`
        : ''}
    ${closedNote}
    ${familyDayCareNote}
    ${notInRegisterNote}
  </div>

  <!-- Score (hover to expand QA breakdown) -->
  ${centre.not_in_register ? '' : `<div style="margin-bottom:10px;position:relative;">
    <span style="font-size:0.82rem;color:#6b7280;">NQS Score: </span>
    <span id="childcare-score-${id}"
          style="font-weight:700;color:${color};font-size:1.05rem;
                 cursor:help;border-bottom:2px dotted ${color};padding-bottom:1px;"
          onmouseenter="document.getElementById('childcare-qa-${id}').style.display='block'"
          onmouseleave="document.getElementById('childcare-qa-${id}').style.display='none'"
          title="Hover to see Quality Area breakdown"
    >${score}/21</span>

    <!-- QA tooltip card -->
    <div id="childcare-qa-${id}"
         style="display:none;position:absolute;top:calc(100% + 4px);left:0;
                background:#fff;border:1px solid #e5e7eb;border-radius:8px;
                padding:10px 12px;z-index:9999;min-width:270px;
                box-shadow:0 6px 20px rgba(0,0,0,0.15);">
      <div style="font-size:0.72rem;font-weight:700;color:#6b7280;
                  margin-bottom:6px;letter-spacing:0.06em;text-transform:uppercase;">
        Quality Area Ratings
      </div>
      ${qaRows}
    </div>
  </div>`}

  ${centre.overall_rating
    ? `<div style="margin-bottom:8px;font-size:0.82rem;">
         ⭐ <strong>Overall:</strong> ${centre.overall_rating}
       </div>` : ''}

  <!-- Services -->
  ${serviceItems
    ? `<div style="margin-top:8px;padding-top:8px;border-top:1px dotted #e5e7eb;">
         <div style="font-size:0.72rem;font-weight:700;color:#6b7280;
                     margin-bottom:5px;letter-spacing:0.06em;text-transform:uppercase;">
           Services Offered
         </div>
         ${serviceItems}
       </div>` : ''}

</div>`;
}

// ── Marker factory ─────────────────────────────────────────────────────────────

function createChildcareMarker(centre) {
    const marker = L.marker(
        [centre.latitude, centre.longitude],
        { icon: createChildcareIcon(getChildcareColor(centre.score)) }
    );
    marker.bindPopup(createChildcarePopup(centre), { maxWidth: 350 });
    if (window.innerWidth > 768) {
        marker.bindTooltip(centre.service_name || 'Childcare Centre', {
            permanent: false, direction: 'top', offset: [0, -18],
            className: 'playground-tooltip',
        });
    }
    marker.childcareData = centre;
    return marker;
}

// ── Filtering ─────────────────────────────────────────────────────────────────

function getChildcareScoreRange() {
    if (!childcareScoreSlider?.noUiSlider) return [0, 28];
    const vals = childcareScoreSlider.noUiSlider.get();
    return [Math.round(parseFloat(vals[0])), Math.round(parseFloat(vals[1]))];
}

function childcareMatchesFilters(centre, minScore, maxScore) {
    if (!centre.latitude || !centre.longitude) return false;

    const score = centre.score ?? 0;
    if (score < minScore || score > maxScore) return false;

    // If any service checkboxes are ticked, the centre must offer at least one of them
    return childcareServiceFilters.size === 0
        || childcareServices(centre).some(key => childcareServiceFilters.has(key));
}

// Adds and removes only the pins that changed, so moving the map doesn't close
// an open pop-up or fold up pins that are fanned out.
function filterChildcareMarkers() {
    if (!childcareLayerGroup || !map) return;

    const [minScore, maxScore] = getChildcareScoreRange();
    const wanted = new Map([...childcareAllLoaded, ...extraKindies]
        .filter(centre => childcareMatchesFilters(centre, minScore, maxScore))
        .map(centre => [centre.service_approval_number, centre]));

    const toRemove = [];
    childcareMarkers.forEach((marker, id) => {
        if (wanted.has(id)) return;
        toRemove.push(marker);
        childcareMarkers.delete(id);
    });

    const toAdd = [];
    wanted.forEach((centre, id) => {
        if (childcareMarkers.has(id)) return;
        const marker = createChildcareMarker(centre);
        childcareMarkers.set(id, marker);
        toAdd.push(marker);
    });

    if (toRemove.length) childcareLayerGroup.removeLayers(toRemove);
    if (toAdd.length)    childcareLayerGroup.addLayers(toAdd);

    updateChildcareCount();
}

// After the map moves: wait until fanned-out pins are folded up again.
function refreshChildcareAfterMove() {
    if (childcareLayerGroup._spiderfied) {
        childcareRefreshWaiting = true;
        return;
    }
    childcareRefreshWaiting = false;
    filterChildcareMarkers();
}

function updateChildcareCount() {
    if (activeFilterTab !== 'childcare') return;
    const bounds = map.getBounds();
    let count = 0;
    childcareLayerGroup?.eachLayer(m => {
        if (bounds.contains(m.getLatLng())) count++;
    });
    document.querySelectorAll('.playgroundCount').forEach(el => {
        el.textContent = `${count} centre${count !== 1 ? 's' : ''}`;
    });
}

// ── Viewport loading ──────────────────────────────────────────────────────────

async function loadChildcareForViewport() {
    if (!map) return;
    if (childcareIsLoading) {
        childcareMovedWhileLoading = true;
        return;
    }
    childcareIsLoading = true;

    try {
        const bounds    = map.getBounds().pad(0.15);
        const boundsKey = [
            bounds.getSouth().toFixed(2), bounds.getWest().toFixed(2),
            bounds.getNorth().toFixed(2), bounds.getEast().toFixed(2),
        ].join(',');

        if (childcareLoadedBounds.has(boundsKey)) {
            refreshChildcareAfterMove();
            return;
        }

        const COLUMNS = [
            'service_approval_number', 'service_name', 'service_type', 'conditions_on_approval',
            'service_address', 'suburb', 'postcode',
            'latitude', 'longitude',
            'score', 'number_of_approved_places', 'overall_rating', 'temporarily_closed',
            ...QA_FIELDS,
            ...Object.keys(CHILDCARE_SERVICE_LABELS),
            'url',
        ].join(',');

        const freeKindy = loadFreeKindy();
        const { data, error } = await supabaseClient
            .from('childcare_qld_with_url')
            .select(COLUMNS)
            .not('latitude', 'is', null)
            .not('longitude', 'is', null)
            .gte('latitude',  bounds.getSouth())
            .lte('latitude',  bounds.getNorth())
            .gte('longitude', bounds.getWest())
            .lte('longitude', bounds.getEast());
        await freeKindy;

        if (error) throw new Error(error.message);

        // Merge into cache (deduplicate by service_approval_number)
        const existingIds = new Set(childcareAllLoaded.map(c => c.service_approval_number));
        data.forEach(c => {
            if (!existingIds.has(c.service_approval_number)) childcareAllLoaded.push(c);
        });

        childcareLoadedBounds.add(boundsKey);
        // Prevent unbounded cache growth
        if (childcareLoadedBounds.size > 25) {
            childcareLoadedBounds.clear();
            childcareAllLoaded = [...data];
        }

        console.log(`✅ Childcare: ${data.length} new, ${childcareAllLoaded.length} total cached`);
        refreshChildcareAfterMove();

    } catch (err) {
        console.error('❌ Childcare load error:', err);
    } finally {
        childcareIsLoading = false;
        if (childcareMovedWhileLoading) {
            childcareMovedWhileLoading = false;
            loadChildcareForViewport();
        }
    }
}

// ── Toggle layer (right-hand button) ──────────────────────────────────────────

function toggleChildcare() {
    const btn = document.getElementById('toggleChildcareBtn');
    if (childcareVisible) {
        map.removeLayer(childcareLayerGroup);
        childcareVisible = false;
        btn?.classList.add('childcare-hidden');
    } else {
        map.addLayer(childcareLayerGroup);
        childcareVisible = true;
        btn?.classList.remove('childcare-hidden');
        loadChildcareForViewport();          // trigger first load
        switchFilterTab('childcare');        // flip sidebar tab
    }
    updateTopicCount();
}

// ── Score slider ──────────────────────────────────────────────────────────────

function initialiseChildcareScoreSlider() {
    const el = document.getElementById('childcareScoreSlider');
    if (!el || !window.noUiSlider) return;

    el.classList.add('size-slider-track');
    noUiSlider.create(el, {
        start:   [0, 21],
        connect: true,
        range:   { min: 0, max: 21 },
        step:    1,
    });
    childcareScoreSlider = el;

    el.noUiSlider.on('update', (values) => {
        const min = Math.round(parseFloat(values[0]));
        const max = Math.round(parseFloat(values[1]));

        const minLbl = document.getElementById('childcareScoreMinLabel');
        const maxLbl = document.getElementById('childcareScoreMaxLabel');
        if (minLbl) minLbl.textContent = min;
        if (maxLbl) maxLbl.textContent = max;

        const handles = el.querySelectorAll('.noUi-handle');
        if (handles[0]) handles[0].style.background = getChildcareColor(min);
        if (handles[1]) handles[1].style.background = getChildcareColor(max);

        if (childcareVisible) filterChildcareMarkers();
    });

    // Set initial handle colours
    const handles = el.querySelectorAll('.noUi-handle');
    if (handles[0]) handles[0].style.background = '#6b7280';
    if (handles[1]) handles[1].style.background = '#16a34a';
}

// ── Service filter checkboxes ──────────────────────────────────────────────────

function initialiseChildcareServiceFilters() {
    const apply = () => {
        childcareServiceFilters.clear();
        document.querySelectorAll('.childcare-service-cb:checked').forEach(checked => {
            childcareServiceFilters.add(checked.value);
        });
        if (childcareVisible) filterChildcareMarkers();
    };
    document.querySelectorAll('.childcare-service-cb').forEach(cb => cb.addEventListener('change', apply));

    // "Kindy" ticks or unticks its three types, and shows a dash when only some are ticked
    const all   = document.getElementById('childcareKindyAll');
    const types = [...document.querySelectorAll('.childcare-service-cb')].filter(cb => cb.value in KINDY_TYPES);
    if (!all) return;
    all.addEventListener('change', () => {
        types.forEach(cb => { cb.checked = all.checked; });
        apply();
    });
    types.forEach(cb => cb.addEventListener('change', () => {
        const ticked = types.filter(t => t.checked).length;
        all.checked = ticked === types.length;
        all.indeterminate = ticked > 0 && ticked < types.length;
    }));
}

// ── Patch updateTopicCount to handle childcare tab ────────────────────────────

(function patchUpdateTopicCount() {
    const _orig = window.updateTopicCount;
    window.updateTopicCount = function () {
        if (typeof activeFilterTab !== 'undefined' && activeFilterTab === 'childcare') {
            updateChildcareCount();
        } else {
            _orig?.call(this);
        }
    };
})();

// ── Initialise everything ─────────────────────────────────────────────────────

function initChildcareLayer() {
    // Same grouping as playgrounds, events and libraries. Clicking a group zooms in,
    // or fans the centres out when they share a spot.
    childcareLayerGroup = L.markerClusterGroup({
        maxClusterRadius: 50, spiderfyOnMaxZoom: true,
        showCoverageOnHover: false, zoomToBoundsOnClick: true,
        iconCreateFunction: createChildcareClusterIcon,
    });
    childcareLayerGroup.on('unspiderfied', () => {
        // Wait for the fold-up to finish before changing any pins
        if (childcareRefreshWaiting) setTimeout(refreshChildcareAfterMove, 0);
    });
    // Do NOT add to map yet — layer starts OFF

    // Append toggle button to the existing right-hand button container
    const container = document.getElementById('toggleButtonContainer');
    if (container) {
        const btn = document.createElement('button');
        btn.id        = 'toggleChildcareBtn';
        btn.className = 'toggle-events-btn childcare-hidden';
        btn.innerHTML = `<span class="events-icon">🏫</span>
                         <span class="events-text">Childcare</span>`;
        btn.addEventListener('click', toggleChildcare);
        container.appendChild(btn);
    }

    // Reload on map pan / zoom
    map.on('moveend', () => {
        if (childcareVisible) loadChildcareForViewport();
        if (activeFilterTab === 'childcare') updateChildcareCount();
    });
    map.on('zoomend', () => {
        if (activeFilterTab === 'childcare') updateChildcareCount();
    });

    initialiseChildcareScoreSlider();
    initialiseChildcareServiceFilters();
}

// ── Boot: wait for main app to create `map` and `#toggleButtonContainer` ─────

document.addEventListener('DOMContentLoaded', () => {
    const ready = setInterval(() => {
        if (window.map && document.getElementById('toggleButtonContainer')) {
            clearInterval(ready);
            initChildcareLayer();
        }
    }, 80);
});
