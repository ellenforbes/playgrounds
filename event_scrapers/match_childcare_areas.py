"""
match_childcare_areas.py
Works out which council and ABS SA2 area each childcare centre is in and saves it in the childcare_areas
table, which the statistics page reads. Runs straight after the monthly childcare import. Every centre is
matched again on each run, so new centres are added, moved pins corrected and closed centres dropped.

Council boundaries: © State of Queensland (Department of Resources).
SA2 boundaries: ABS SA2 2021, from the Digital Atlas of Australia (CC BY 4.0).

    python match_childcare_areas.py                  update Supabase
    python match_childcare_areas.py --preview x.csv  save the matches to a file instead

Needs SUPABASE_URL and SUPABASE_KEY.
"""

import csv
import datetime as dt
import re
import sys

import match_playground_sa2 as sa2
from scraper_guard import require_min_records, require_supabase_credentials

COUNCIL_LAYER = ('https://spatial-gis.information.qld.gov.au/arcgis/rest/services/'
                 'PlanningCadastre/LandParcelPropertyFramework/MapServer/20/query')
TABLE = 'childcare_areas'
MIN_CENTRES = 2500
MIN_COUNCILS = 70  # Queensland has 78, counting Weipa


def load_centres(supabase):
    found = []
    while True:
        page = (supabase.table('childcare_queensland').select('service_approval_number,latitude,longitude')
                .order('service_approval_number').range(len(found), len(found) + 999).execute().data)
        found += page
        if not page:
            break
    return [{'uid': r['service_approval_number'], 'lat': r['latitude'], 'lng': r['longitude']}
            for r in found if r['latitude'] and r['longitude']]


def fetch_councils():
    """Every Queensland council, in the same form as the SA2 areas. "Brisbane City" is saved as "Brisbane"."""
    councils, offset = {}, 0
    while True:
        data = sa2.fetch({'where': '1=1', 'outFields': 'lga_code,lga', 'outSR': 4326, 'geometryPrecision': 6,
                          'maxAllowableOffset': sa2.DETAIL, 'orderByFields': 'objectid', 'resultOffset': offset,
                          'resultRecordCount': 10, 'f': 'json'}, COUNCIL_LAYER)
        for f in data['features']:
            rings = f['geometry']['rings']
            xs = [pt[0] for ring in rings for pt in ring]
            ys = [pt[1] for ring in rings for pt in ring]
            name = re.sub(r' (City|Shire|Regional|Aboriginal Shire|Town)$', '', f['attributes']['lga'])
            councils[f['attributes']['lga_code']] = (name, rings, (min(xs), min(ys), max(xs), max(ys)))
        offset += len(data['features'])
        if not data['features']:
            return councils


def main():
    from supabase import create_client
    supabase = create_client(*require_supabase_credentials())
    centres = load_centres(supabase)
    require_min_records(centres, MIN_CENTRES, 'Childcare centres')

    councils = fetch_councils()
    require_min_records(councils, MIN_COUNCILS, 'Councils')
    in_council, no_council = sa2.match(centres, councils)
    in_area, no_area = sa2.match(centres, sa2.fetch_areas(centres))
    council_of = {m['uid']: m['sa2_name'] for m in in_council}
    matches = [{'service_approval_number': m['uid'], 'lga': council_of[m['uid']],
                'sa2_code': m['sa2_code'], 'sa2_name': m['sa2_name']}
               for m in in_area if m['uid'] in council_of]
    print(f'{len(matches)} of {len(centres)} centres matched '
          f'({len(no_council)} not in a council, {len(no_area)} not in an SA2 area)')
    require_min_records(matches, int(len(centres) * sa2.MIN_MATCHED), 'Matches')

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
    supabase.table(TABLE).delete().lt('updated_at', started).execute()  # centres that no longer exist
    print(f'✓ Saved {len(matches)} matches')


if __name__ == '__main__':
    main()
