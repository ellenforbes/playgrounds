"""
build_qld_areas.py
Saves every Queensland council (with its number of children) and every SA2 area (with the councils it is in)
in api/_qld_areas.json, so the childcare statistics cover the whole state, including places with no centre.

Run by hand, and commit the file it writes. It only needs running again when there are new population
figures or boundaries. It needs no keys and doesn't touch Supabase.

Children by council: ABS Regional population by age and sex, 2024.
SA2 boundaries: ABS SA2 2021. Both from the Digital Atlas of Australia (CC BY 4.0).
Council boundaries: © State of Queensland (Department of Resources).

    python build_qld_areas.py
"""

import collections
import json
import pathlib
import re

import match_playground_sa2 as sa2
from match_childcare_areas import MIN_COUNCILS, fetch_councils
from scraper_guard import require_min_records

YEAR = 2024
POPULATION_LAYER = ('https://services-ap1.arcgis.com/ypkPEy1AmwPKGNNv/arcgis/rest/services/'
                    'ERP_Age_Sex_2024_LGA_2024/FeatureServer/0/query')
OUTPUT = pathlib.Path(__file__).parent.parent / 'api' / '_qld_areas.json'
MIN_AREAS = 540   # Queensland has 546 with a boundary
STEPS = 12        # each area is tested at up to 12 x 12 points to find the council covering most of it


def fetch_population():
    """{council: children by age}, with names as on the statistics page."""
    data = sa2.fetch({'where': "state_code_2021='3'", 'outFields': 'lga_name_2024,p_0_4,p_5_9,p_10_14',
                      'returnGeometry': 'false', 'resultRecordCount': 1000, 'f': 'json'}, POPULATION_LAYER)
    rows = [f['attributes'] for f in data['features']]
    return {re.sub(r' \(.*\)$', '', r['lga_name_2024']): r for r in rows}


def fetch_sa2_areas():
    areas, offset = {}, 0
    while True:
        data = sa2.fetch({'where': "sa2_code_2021 LIKE '3%'", 'outFields': 'sa2_code_2021,sa2_name_2021', 'outSR': 4326,
                          'geometryPrecision': 5, 'maxAllowableOffset': 0.0005, 'orderByFields': 'objectid',
                          'resultOffset': offset, 'resultRecordCount': sa2.PAGE, 'f': 'json'})
        for f in data['features']:
            rings = (f.get('geometry') or {}).get('rings')
            if rings:
                xs = [pt[0] for ring in rings for pt in ring]
                ys = [pt[1] for ring in rings for pt in ring]
                areas[str(f['attributes']['sa2_code_2021'])] = (
                    f['attributes']['sa2_name_2021'], rings, (min(xs), min(ys), max(xs), max(ys)))
        offset += len(data['features'])
        if not data['features']:
            return areas


def mostly_in(rings, places):
    """The place (council or SA2 area) covering most of a shape."""
    xs = [pt[0] for ring in rings for pt in ring]
    ys = [pt[1] for ring in rings for pt in ring]
    west, south, width, height = min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys)
    points = [{'uid': None, 'lng': west + width * (i + 0.5) / STEPS, 'lat': south + height * (j + 0.5) / STEPS}
              for i in range(STEPS) for j in range(STEPS)]
    inside = [p for p in points if sa2.contains(rings, p['lng'], p['lat'])]
    found, _ = sa2.match(inside, places)
    return collections.Counter(m['sa2_code'] for m in found).most_common(1)[0][0] if found else None


def main():
    councils = fetch_councils()
    require_min_records(councils, MIN_COUNCILS, 'Councils')
    names = {name for name, *_ in councils.values()}
    population = fetch_population()
    if names != set(population):
        raise SystemExit(f'Council names differ. Only in boundaries: {sorted(names - set(population))}. '
                         f'Only in population: {sorted(set(population) - names)}')

    areas = fetch_sa2_areas()
    require_min_records(areas, MIN_AREAS, 'SA2 areas')
    main = {code: mostly_in(rings, councils) for code, (_, rings, _) in areas.items()}
    missing = [areas[code][0] for code, council in main.items() if council is None]
    if missing:
        raise SystemExit(f'No council found for: {missing}')

    # The main council comes first. Some remote and First Nations councils only have part of an area,
    # so they are added to the area that most of the council is in.
    lgas = {code: [councils[council][0]] for code, council in main.items()}
    for council, (name, rings, _) in councils.items():
        if council not in main.values():
            lgas[mostly_in(rings, areas)].append(name)
    rows = [{'sa2_code': code, 'sa2_name': areas[code][0], 'lgas': lgas[code]} for code in sorted(areas)]

    lines = lambda items: ',\n'.join('  ' + json.dumps(i, ensure_ascii=False) for i in items)
    council_rows = [{'lga': lga, 'population_year': YEAR, 'age_0_4': p['p_0_4'], 'age_5_9': p['p_5_9'],
                     'age_10_14': p['p_10_14']} for lga, p in sorted(population.items())]
    OUTPUT.write_text(f'{{"councils": [\n{lines(council_rows)}\n],\n"areas": [\n{lines(rows)}\n]}}\n',
                      encoding='utf-8', newline='\n')
    print(f'✓ Saved {len(council_rows)} councils and {len(rows)} SA2 areas')


if __name__ == '__main__':
    main()
