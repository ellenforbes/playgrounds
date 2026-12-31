"""
match_playground_cafes.py
Finds the nearest cafe within 200 m of each playground and saves it in the playground_cafes table.
The closest one is used even if it has no name, so the name can be checked and added later.

Cafes are places OpenStreetMap lists as a cafe or coffee shop. Restaurants, bakeries and takeaways only
count if they are also marked as a coffee shop. Distances are straight lines from the playground's pin.

Source: © OpenStreetMap contributors, free to reuse with credit (ODbL).

    python match_playground_cafes.py                  update Supabase
    python match_playground_cafes.py --preview x.csv  save the matches to a file instead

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

from rate_playground_transit import load_playgrounds, metres
from scraper_guard import require_min_records, require_supabase_credentials

SERVERS = ['https://overpass-api.de/api/interpreter', 'https://overpass.kumi.systems/api/interpreter']
TABLE = 'playground_cafes'
WITHIN_M = 200
MIN_PLAYGROUNDS, MIN_CAFES, MIN_MATCHES = 1000, 1500, 200  # stop rather than save a half-empty list
CELL = 0.5    # degrees; cafes are fetched only for squares with a playground in them
MARGIN = 0.003  # about 300 m, so a cafe just over the edge of a square isn't missed


def fetch_cafes(playgrounds):
    """[(lat, lng, name or None)] for every cafe in the same squares as the playgrounds."""
    parts = []
    for y, x in sorted({(p['lat'] // CELL, p['lng'] // CELL) for p in playgrounds}):
        box = f'({y * CELL - MARGIN},{x * CELL - MARGIN},{(y + 1) * CELL + MARGIN},{(x + 1) * CELL + MARGIN})'
        parts += [f'nwr["amenity"="cafe"]{box};', f'nwr["shop"="coffee"]{box};', f'nwr["cuisine"~"coffee"]{box};']
    query = f'[out:json][timeout:120];({"".join(parts)});out center tags;'

    for attempt in range(4):
        try:
            request = urllib.request.Request(SERVERS[attempt % len(SERVERS)], headers={'User-Agent': 'playground-map/1.0'},
                                             data=urllib.parse.urlencode({'data': query}).encode())
            with urllib.request.urlopen(request, timeout=150) as response:
                data = json.load(response)
            if data.get('remark'):  # the server ran out of time, so the list is incomplete
                raise RuntimeError(data['remark'])
            break
        except Exception as error:
            print(f'OpenStreetMap request failed ({error})')
            if attempt == 3:
                sys.exit('❌ Could not get cafes from OpenStreetMap. Not updating Supabase.')
            time.sleep(20)

    cafes = []
    for e in data['elements']:
        place = e.get('center', e)
        if 'lat' in place and e['tags'].get('access') != 'private':
            tags = e['tags']
            cafes.append((place['lat'], place['lon'], tags.get('name') or tags.get('brand') or tags.get('operator')))
    return cafes


def match(playgrounds, cafes):
    """[{uid, name, distance_m}] for playgrounds with a cafe close enough."""
    squares = collections.defaultdict(list)
    for cafe in cafes:
        squares[round(cafe[0] * 100), round(cafe[1] * 100)].append(cafe)
    found = []
    for p in playgrounds:
        y, x = round(p['lat'] * 100), round(p['lng'] * 100)
        near = [(metres(p['lat'], p['lng'], lat, lng), name) for i in (-1, 0, 1) for j in (-1, 0, 1)
                for lat, lng, name in squares.get((y + i, x + j), ())]
        near = [n for n in near if n[0] <= WITHIN_M]
        if near:
            distance, name = min(near, key=lambda n: n[0])
            found.append({'uid': p['uid'], 'name': name, 'distance_m': round(distance)})
    return found


def main():
    from supabase import create_client
    supabase = create_client(*require_supabase_credentials())
    playgrounds = load_playgrounds(supabase)
    require_min_records(playgrounds, MIN_PLAYGROUNDS, 'Playgrounds')
    cafes = fetch_cafes(playgrounds)
    require_min_records(cafes, MIN_CAFES, 'Cafes')
    matches = match(playgrounds, cafes)
    require_min_records(matches, MIN_MATCHES, f'Playgrounds with a cafe within {WITHIN_M} m')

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
    supabase.table(TABLE).delete().lt('updated_at', started).execute()  # no longer has a cafe nearby
    print(f'✓ Saved {len(matches)} playgrounds with a cafe nearby')


if __name__ == '__main__':
    main()
