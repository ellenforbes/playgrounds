"""
Finds the location of Queensland street addresses using the Queensland Government's address data
(© State of Queensland, Department of Resources), and says how exact each location is.

Accuracy, best first:
    manual  - set by hand in geocode_cache; never changed by the importer
    exact   - the address itself, or the named school
    near    - a neighbouring house number, or the corner of the two streets
    street  - somewhere on the right street
    old     - the location we already had: in the right area, but not confirmed
    suburb  - only the middle of the suburb
Everything below "near" is looked up again at each import.
"""

import json
import math
import re
import time
import urllib.parse
import urllib.request
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from statistics import median

BASE = 'https://spatial-gis.information.qld.gov.au/arcgis/rest/services'
ADDRESSES = f'{BASE}/PlanningCadastre/LandParcelPropertyFramework/MapServer/0/query'
SUBURBS = f'{BASE}/PlanningCadastre/LandParcelPropertyFramework/MapServer/19/query'
PLACES = f'{BASE}/Location/QldLocator/GeocodeServer/geocodeAddresses'

GOOD = ('manual', 'exact', 'near')
MARGIN = 0.03          # degrees (about 3 km) allowed around a suburb, as people often name the next one
WORKERS = 4

STREET_TYPES = {
    'st': 'Street', 'rd': 'Road', 'ave': 'Avenue', 'av': 'Avenue', 'dr': 'Drive', 'drv': 'Drive',
    'dve': 'Drive', 'ct': 'Court', 'crt': 'Court', 'pde': 'Parade', 'cres': 'Crescent',
    'cr': 'Crescent', 'pl': 'Place', 'tce': 'Terrace', 'hwy': 'Highway', 'ln': 'Lane', 'cl': 'Close',
    'blvd': 'Boulevard', 'bvd': 'Boulevard', 'boulevarde': 'Boulevard', 'esp': 'Esplanade',
    'cct': 'Circuit', 'pkwy': 'Parkway', 'pwy': 'Parkway', 'gr': 'Grove', 'gve': 'Grove', 'sq': 'Square',
}
TYPES = '|'.join(sorted(set(STREET_TYPES.values()) | {'Way', 'Mall', 'Rise', 'Track', 'Quay', 'Walk', 'Outlook',
                                                      'Chase', 'Link', 'Ridge', 'Row', 'Loop'}))
DIRECTIONS = r'(?:\s(?:North|South|East|West))?'


def km(lat1, lng1, lat2, lng2):
    return math.hypot((lat1 - lat2) * 111.2, (lng1 - lng2) * 111.2 * math.cos(math.radians(lat1)))


def letters(text):
    return re.sub(r'[^a-z]', '', (text or '').lower())


def title(text):
    text = re.sub(r'\bMt\b\.?', 'Mount', (text or '').strip(), flags=re.I)
    return ' '.join(w[:1].upper() + w[1:].lower() for w in text.split())


def post(url, params):
    data = urllib.parse.urlencode({**params, 'f': 'json'}).encode()
    request = urllib.request.Request(url, data=data, headers={'User-Agent': 'PlaygroundFinderMap/1.0'})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=40) as response:
                result = json.loads(response.read())
            break
        except (OSError, ValueError) as e:      # timeouts, dropped connections and half-finished replies
            if attempt == 3:
                raise
            print(f'  Address service was slow ({e}), trying again')
            time.sleep(5 * (attempt + 1))
    if 'error' in result:
        raise RuntimeError(f"Queensland address service: {result['error']}")
    return result


# ── Reading an address ───────────────────────────────────────────────────────

def read_address(address):
    """Split an address into numbered streets, all streets, and a school name if there is one."""
    text = re.sub(r'\s+', ' ', (address or '').replace('’', "'")).strip(' ,.')
    text = re.sub(r"\b([A-Za-z]+)\b\.?(?=\s*(?:$|,|\(|&|/|\band\b|\bNorth\b|\bSouth\b|\bEast\b|\bWest\b))",
                  lambda m: STREET_TYPES.get(m[1].lower(), m[0]), text, flags=re.I)
    # "Cnr Lock and Davadi Streets" means Lock Street and Davadi Street
    text = re.sub(r"([A-Za-z']+)\s*(?:and|&|/)\s*([A-Za-z']+)\s+(Street|Road|Avenue|Drive)s\b",
                  r'\1 \3 and \2 \3', text, flags=re.I)

    street = rf"([A-Za-z'][A-Za-z' .-]*?\s(?:{TYPES}){DIRECTIONS})\b"
    numbered = []
    for m in re.finditer(rf'(?<![\w])(\d+)[A-Za-z]?\s*(?:[-–&/]\s*(\d+)[A-Za-z]?)?,?\s+{street}', text, re.I):
        if re.search(r'\blot\s*$', text[:m.start()], re.I):      # a lot number isn't a street number
            continue
        first, last = int(m[1]), int(m[2] or m[1])
        if '/' in text[m.start():m.start(3)]:      # "5/22 Smith Street" is unit 5 at number 22
            first = last
        numbered.append((min(first, last), max(first, last), title(m[3])))
    numbered.reverse()                             # the street number comes after any unit or shop number

    streets = [s for _, _, s in numbered]
    for part in re.split(r',|&|/|\band\b|\bcnr\b|\bcorner\b|\boff\b|\bof\b|\d+[A-Za-z]?\b', text, flags=re.I):
        m = re.search(rf"((?:[A-Za-z'.-]+\s){{1,3}}?(?:{TYPES}){DIRECTIONS})\s*$", part.strip(), re.I)
        if m:
            streets.append(title(m[1]))
    streets = list(dict.fromkeys(streets))

    m = re.search(r"([A-Za-z][\w'. &-]*?\b(?:School|College|Academy|Grammar))\b",
                  re.sub(r'^\s*(?:c/-|c/o|c/)\s*', '', text, flags=re.I), re.I)
    return numbered, streets, m[1].strip() if m else None


# ── Working out where the suburb is ──────────────────────────────────────────

def load_suburbs():
    result = post(SUBURBS, {'where': '1=1', 'outFields': 'locality,lga', 'returnGeometry': 'true',
                            'maxAllowableOffset': 0.005, 'geometryPrecision': 4, 'outSR': 4326})
    if len(result['features']) < 3000:
        raise RuntimeError('Queensland address service: the suburb list is incomplete')
    suburbs = defaultdict(list)
    for feature in result['features']:
        points = [p for ring in (feature.get('geometry') or {}).get('rings', []) for p in ring]
        if points:
            lngs, lats = [p[0] for p in points], [p[1] for p in points]
            suburbs[letters(feature['attributes']['locality'])].append(
                (min(lats), max(lats), min(lngs), max(lngs), feature['attributes']['locality']))
    return suburbs


def middle(box):
    return (box[0] + box[1]) / 2, (box[2] + box[3]) / 2


def find_area(suburbs, suburb, postcode_middle):
    """The box around a suburb. Of several with the same name, the one nearest the rest of its postcode."""
    name = letters(title(suburb))
    options = suburbs.get(name)
    if not options:      # "Toowoomba" and "Gladstone" aren't suburbs, but "Toowoomba City" and "Gladstone Central" are
        options = suburbs.get(name + 'city') or suburbs.get(name + 'central')
        if options:
            options = [(b[0] - .05, b[1] + .05, b[2] - .05, b[3] + .05, b[4]) for b in options]
    if options:
        if postcode_middle:
            return min(options, key=lambda b: km(*middle(b), *postcode_middle))
        return options[0] if len(options) == 1 else None
    if postcode_middle:
        lat, lng = postcode_middle
        return lat - .07, lat + .07, lng - .07, lng + .07, None
    return None


def inside(area, lat, lng, margin=MARGIN):
    return (area[0] - margin <= lat <= area[1] + margin) and (area[2] - margin <= lng <= area[3] + margin)


# ── Asking the address service ───────────────────────────────────────────────

def quote(text):
    return "'" + text.replace("'", "''") + "'"


def query_addresses(where):
    rows = []
    while True:
        result = post(ADDRESSES, {
            'where': where, 'returnGeometry': 'false', 'orderByFields': 'objectid', 'resultOffset': len(rows),
            'outFields': 'street_no_1,street_no_2,street_full,street_name,locality,latitude,longitude'})
        rows += [f['attributes'] for f in result['features']]
        if not result.get('exceededTransferLimit') or not result['features']:
            return rows


def fetch_streets(wanted, field):
    """wanted: {(street, area)}. Returns {(street, area): [addresses]}."""
    wanted = sorted(wanted, key=str)
    batches = [wanted[i:i + 12] for i in range(0, len(wanted), 12)]

    def run(batch):
        return query_addresses(' OR '.join(
            f"({field}={quote(street)} AND latitude>{a[0] - MARGIN:.4f} AND latitude<{a[1] + MARGIN:.4f}"
            f" AND longitude>{a[2] - MARGIN:.4f} AND longitude<{a[3] + MARGIN:.4f})" for street, a in batch))

    found = {}
    with ThreadPoolExecutor(WORKERS) as pool:
        for batch, rows in zip(batches, pool.map(run, batches)):
            by_street = defaultdict(list)
            for row in rows:
                if row['latitude'] and row['longitude']:
                    by_street[letters(row[field])].append(row)
            for street, area in batch:
                found[(street, area)] = [r for r in by_street[letters(street)]
                                         if inside(area, r['latitude'], r['longitude'])]
    return found


def find_schools(items):
    """items: [(school, suburb, area)]. Returns the school's (lat, lng, name), or None, for each."""
    results = []
    for start in range(0, len(items), 400):
        batch = items[start:start + 400]
        records = [{'attributes': {'OBJECTID': i, 'SingleLine': f'{school}, {title(suburb)}, Queensland'}}
                   for i, (school, suburb, _) in enumerate(batch)]
        response = post(PLACES, {'addresses': json.dumps({'records': records}), 'outSR': 4326})
        by_id = {l['attributes']['ResultID']: l for l in response['locations']}
        for i, (school, _, area) in enumerate(batch):
            match = by_id.get(i) or {}
            point, about = match.get('location') or {}, match.get('attributes') or {}
            ok = (about.get('Addr_type') == 'POI' and isinstance(point.get('x'), (int, float))
                  and letters(school) in letters(about.get('Match_addr'))
                  and inside(area, point['y'], point['x']))
            results.append((point['y'], point['x'], about['Match_addr']) if ok else None)
    return results


# ── Choosing the best match ──────────────────────────────────────────────────

def number(value):
    digits = re.sub(r'\D', '', value or '')
    return int(digits) if digits else None


def describe(row):
    return f"{row['street_no_1'] or ''} {row['street_full']}, {row['locality']}".strip()


def suburb_of(row):
    return letters(re.sub(r'\(.*', '', row['locality'] or ''))


def match_number(rows, first, last, suburb, neighbours):
    """
    Returns (accuracy, address) for a street number, or None. A close number in the right suburb
    beats the exact number in a suburb nearby, as many street names are used more than once.
    """
    best = None
    for row in rows:
        low = number(row['street_no_1'])
        if low is None:
            continue
        high = max(low, number(row['street_no_2']) or low)
        gap = max(0, low - last, first - high)
        if gap > max(10, first * 0.05):
            continue
        place = suburb_of(row)
        level = 0 if place == letters(title(suburb)) else 1 if place in neighbours else 2
        rank = (level, gap, (low - first) % 2)
        if best is None or rank < best[0]:
            best = (rank, row)
    if not best:
        return None
    level, gap, _ = best[0]
    if level == 2:      # neither the suburb given nor one with the same postcode, so not certain
        return ('street', best[1]) if gap == 0 else None
    return ('exact' if gap == 0 else 'near'), best[1]


def match_corner(a_rows, b_rows):
    pairs = ((km(a['latitude'], a['longitude'], b['latitude'], b['longitude']), a)
             for a in a_rows for b in b_rows)
    closest = min(pairs, key=lambda p: p[0], default=None)
    return closest[1] if closest and closest[0] < 0.15 else None


def match_street(rows):
    lat, lng = median(r['latitude'] for r in rows), median(r['longitude'] for r in rows)
    return min(rows, key=lambda r: km(lat, lng, r['latitude'], r['longitude']))


def locate(centres, saved):
    """
    centres: {key: (address, suburb, postcode)}
    saved:   {key: (lat, lng, accuracy)} for every address already in geocode_cache
    Returns  {key: (lat, lng, accuracy, matched address)}; a key is left out if nothing was found.
    """
    suburbs = load_suburbs()

    # Some addresses name the real suburb and give a town as the suburb: "15 Pheasant Street, Slade Point", Mackay
    def real_suburb(address, suburb):
        last_part = (address or '').split(',')[-1].strip()
        return last_part if ',' in (address or '') and letters(title(last_part)) in suburbs else suburb
    centres = {k: (a, real_suburb(a, s), p) for k, (a, s, p) in centres.items()}

    by_postcode, neighbours, sharing = defaultdict(list), defaultdict(set), defaultdict(set)
    for key, (lat, lng, _) in saved.items():
        _, suburb, postcode = key.rsplit('|', 2)
        by_postcode[postcode].append((lat, lng))
        neighbours[postcode].add(letters(title(suburb)))
        sharing[(lat, lng)].add(key)
    postcode_middle = {p: (median(a for a, _ in v), median(b for _, b in v)) for p, v in by_postcode.items()}

    area = {k: find_area(suburbs, s, postcode_middle.get(p)) for k, (_, s, p) in centres.items()}
    read = {k: read_address(a) for k, (a, _, _) in centres.items() if area[k]}

    streets = fetch_streets({(s, area[k]) for k, (_, names, _) in read.items() for s in names}, 'street_full')
    rows = {k: {s: streets[(s, area[k])] for s in names} for k, (_, names, _) in read.items()}

    # Try again for streets not found, ignoring whether it's a Street, Road, Avenue...
    def short(street):
        return re.sub(rf'\s(?:{TYPES}){DIRECTIONS}$', '', street, flags=re.I)
    def in_suburb(key, found_rows):
        return [r for r in found_rows if inside(area[key], r['latitude'], r['longitude'], 0)]
    missing = [(k, s) for k in rows for s in rows[k] if not in_suburb(k, rows[k][s])]
    renamed = fetch_streets({(short(s), area[k]) for k, s in missing}, 'street_name')
    for k, s in missing:
        options = in_suburb(k, renamed[(short(s), area[k])])
        if len({r['street_full'] for r in options}) == 1:
            rows[k][s] = options

    found = {}

    def keep(key, accuracy, row):
        found[key] = (row['latitude'], row['longitude'], accuracy, describe(row))

    near = {}
    for k, (numbered, _, _) in read.items():
        for first, last, street in numbered:
            _, suburb, postcode = centres[k]
            match = match_number(rows[k].get(street, []), first, last, suburb, neighbours[postcode])
            if match and match[0] == 'exact':
                keep(k, *match)
                break
            if match and near.get(k, ('street',))[0] == 'street':
                near[k] = match

    schools = [k for k in read if k not in found and read[k][2]]
    for k, place in zip(schools, find_schools([(read[k][2], centres[k][1], area[k]) for k in schools])):
        if place:
            found[k] = (place[0], place[1], 'exact', place[2])

    for k in centres:
        if k in found or not area[k]:
            continue
        close = [r for found_rows in rows[k].values() for r in found_rows
                 if suburb_of(r) == letters(title(centres[k][1])) or suburb_of(r) in neighbours[centres[k][2]]]
        if k in near:
            keep(k, *near[k])
            continue
        close_ids = {id(r) for r in close}
        on_street = [[r for r in found_rows if id(r) in close_ids] or found_rows for found_rows in rows[k].values() if found_rows]
        corner = match_corner(on_street[0], on_street[1]) if len(on_street) > 1 else None
        if corner:
            keep(k, 'near', corner)
            continue

        old = saved.get(k)
        old_ok = old and inside(area[k], old[0], old[1]) and len(sharing[(old[0], old[1])]) == 1
        if on_street:
            nearest = min(km(old[0], old[1], r['latitude'], r['longitude'])
                          for r in on_street[0]) if old_ok else None
            if nearest is not None and nearest < 0.15:      # already on the right street
                found[k] = (old[0], old[1], 'street', on_street[0][0]['street_full'])
            else:
                keep(k, 'street', match_street(on_street[0]))
        elif old_ok:
            found[k] = (old[0], old[1], 'old', None)
        elif old and inside(area[k], old[0], old[1]):       # usually the town centre, so better than the middle
            found[k] = (old[0], old[1], 'suburb', area[k][4])
        elif area[k][4]:
            found[k] = (*middle(area[k]), 'suburb', area[k][4])
    return found
