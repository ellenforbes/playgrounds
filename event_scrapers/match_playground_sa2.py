"""
match_playground_sa2.py
Works out which ABS SA2 area each playground is in and saves it in the playground_sa2 table, which the
statistics page reads. Every playground is matched again on each run, so new playgrounds are added,
moved pins are corrected and deleted playgrounds are dropped.

Boundaries: ABS SA2 2021, from the Digital Atlas of Australia (CC BY 4.0).

    python match_playground_sa2.py                  update Supabase
    python match_playground_sa2.py --preview x.csv  save the matches to a file instead

Needs SUPABASE_URL and SUPABASE_KEY.
"""

import collections
import csv
import datetime as dt
import json
import sys
import time
import urllib.parse
import urllib.request

from rate_playground_transit import load_playgrounds
from scraper_guard import require_min_records, require_supabase_credentials

LAYER = ('https://services-ap1.arcgis.com/ypkPEy1AmwPKGNNv/arcgis/rest/services/'
         'ABS_2021_Census_G01_SA2/FeatureServer/0/query')
TABLE = 'playground_sa2'
MIN_PLAYGROUNDS = 1000
MIN_MATCHED = 0.98  # stop rather than save a half-empty list if the boundaries come back incomplete
CELL = 1.0          # degrees; boundaries are fetched one square at a time, only where there are playgrounds
PAGE = 50
DETAIL = 0.00005    # simplify boundaries to within about 5 m; full detail takes many times longer


def fetch(params, layer=LAYER):
    url = layer + '?' + urllib.parse.urlencode(params)
    for attempt in range(3):
        try:
            with urllib.request.urlopen(url, timeout=60) as response:
                data = json.load(response)
            if 'error' in data:
                raise RuntimeError(data['error'])
            return data
        except Exception:
            if attempt == 2:
                raise
            time.sleep(5)


def fetch_areas(playgrounds):
    """Every SA2 near a playground, as {code: (name, rings, bounding box)}."""
    areas = {}
    for x, y in sorted({(p['lng'] // CELL, p['lat'] // CELL) for p in playgrounds}):
        box = f'{x * CELL},{y * CELL},{(x + 1) * CELL},{(y + 1) * CELL}'
        offset = 0
        while True:
            data = fetch({'where': '1=1', 'geometry': box, 'geometryType': 'esriGeometryEnvelope', 'inSR': 4326,
                          'outSR': 4326, 'spatialRel': 'esriSpatialRelIntersects', 'geometryPrecision': 6, 'maxAllowableOffset': DETAIL,
                          'outFields': 'sa2_code_2021,sa2_name_2021', 'orderByFields': 'objectid',
                          'resultOffset': offset, 'resultRecordCount': PAGE, 'f': 'json'})
            for f in data['features']:
                rings = f.get('geometry', {}).get('rings')
                if rings:
                    xs = [pt[0] for ring in rings for pt in ring]
                    ys = [pt[1] for ring in rings for pt in ring]
                    areas[int(f['attributes']['sa2_code_2021'])] = (
                        f['attributes']['sa2_name_2021'], rings, (min(xs), min(ys), max(xs), max(ys)))
            offset += len(data['features'])
            if not data['features'] or not data.get('exceededTransferLimit'):
                break
    return areas


def contains(rings, x, y):
    """True if the point is inside, counting holes as outside."""
    inside = False
    for ring in rings:
        for (x1, y1), (x2, y2) in zip(ring, ring[1:]):
            if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                inside = not inside
    return inside


def match(playgrounds, areas):
    matches, missed = [], []
    for p in playgrounds:
        x, y = p['lng'], p['lat']
        for code, (name, rings, (west, south, east, north)) in areas.items():
            if west <= x <= east and south <= y <= north and contains(rings, x, y):
                matches.append({'uid': p['uid'], 'sa2_code': code, 'sa2_name': name})
                break
        else:
            missed.append(p)
    return matches, missed


def main():
    from supabase import create_client
    supabase = create_client(*require_supabase_credentials())
    playgrounds = load_playgrounds(supabase)
    require_min_records(playgrounds, MIN_PLAYGROUNDS, 'Playgrounds')

    areas = fetch_areas(playgrounds)
    matches, missed = match(playgrounds, areas)
    print(f'{len(matches)} of {len(playgrounds)} playgrounds matched to {len({m["sa2_code"] for m in matches})} SA2 areas')
    if missed:
        print('Not inside any area (usually a pin just off the coast):', dict(collections.Counter(p['lga'] for p in missed)))
    require_min_records(matches, int(len(playgrounds) * MIN_MATCHED), 'SA2 matches')

    if '--preview' in sys.argv:
        with open(sys.argv[sys.argv.index('--preview') + 1], 'w', newline='', encoding='utf-8-sig') as f:
            writer = csv.DictWriter(f, list(matches[0]))
            writer.writeheader()
            writer.writerows(matches)
        return

    started = dt.datetime.now(dt.timezone.utc).isoformat()
    for m in matches:
        m['updated_at'] = started
    for i in range(0, len(matches), 500):
        supabase.table(TABLE).upsert(matches[i:i + 500]).execute()
    supabase.table(TABLE).delete().lt('updated_at', started).execute()  # playgrounds that no longer exist
    print(f'✓ Saved {len(matches)} matches')


if __name__ == '__main__':
    main()
