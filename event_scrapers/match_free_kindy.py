"""
match_free_kindy.py
Saves which childcare centres are on the Queensland Government's Free Kindy Finder, meaning they run an approved
kindergarten program, in the childcare_free_kindy table. The national register only records this for some daycares.
State school kindies that aren't in the register are saved too, with their address, so the map can show them.
Runs after the monthly childcare import. If the finder changes or can't be reached, the last good list is kept.

The finder gives no approval numbers, so centres are matched on name, address and location.

Source: https://earlychildhood.qld.gov.au/freekindy
© State of Queensland (Department of Education), CC BY 4.0.

    python match_free_kindy.py                  update Supabase
    python match_free_kindy.py --preview x.csv  save the matches, and the services that didn't match, to a file instead

Needs SUPABASE_URL and SUPABASE_KEY.
"""

import csv
import datetime as dt
import re
import sys

import requests

from qld_address_lookup import STREET_TYPES, km
from scraper_guard import require_min_records, require_supabase_credentials

FINDER = 'https://earlychildhood.qld.gov.au/_vti_bin/Z1/ServicesDirectory/service.svc/v1/services/bycategory'
MIN_LISTED = {'Long Day Care': 1500, 'Sessional Kindergarten': 300, 'State Delivered Kindergarten': 80}
MIN_MATCHED = 0.9      # of the long day cares and sessional kindergartens; many state school kindies aren't in the register
TABLE = 'childcare_free_kindy'
KINDY_TICKS = ('preschool_kindergarten_part_of_school', 'preschool_kindergarten_stand_alone')

# Words too common in centre names to show that two are the same
COMMON = set('the and of at pty ltd inc early learning childcare child care centre center kindergarten kindy education '
             'school preschool pre limited association community long day childhood service services kids'.split())


def words(text):
    text = re.sub(r"['’`]", '', (text or '').lower().replace('&', ' and '))
    return re.findall(r'[a-z0-9]+', text)


def is_yes(value):
    return (value or '').strip().lower() == 'yes'


def street_key(address):
    """("160", "roma street") from "Level 1 160 Roma Street": the last number before the street name, and the name."""
    parts = [STREET_TYPES.get(w, w).lower() for w in words(address)]
    numbers = [i for i, w in enumerate(parts) if re.fullmatch(r'\d+[a-z]?', w)]
    if not numbers or not parts[numbers[-1] + 1:]:
        return None
    return parts[numbers[-1]], ' '.join(parts[numbers[-1] + 1:][:2])


def same_name(a, b, suburb):
    """How much of the shorter name's own words the two share, leaving out common words and the suburb."""
    skip = COMMON | set(words(suburb))
    a, b = set(words(a)) - skip, set(words(b)) - skip
    return len(a & b) / min(len(a), len(b)) if a and b else 0


def fetch_listed():
    listed = []
    for category, minimum in MIN_LISTED.items():
        response = requests.get(FINDER, params={'category': category}, headers={'Accept': 'application/json'}, timeout=60)
        response.raise_for_status()
        response.encoding = 'utf-8-sig'
        found = [s for s in response.json() if s.get('Title')]
        require_min_records(found, minimum, f'Free Kindy Finder, {category}')
        for s in found:
            try:
                lat, lng = (float(n) for n in s['geocode'].split(','))
            except (AttributeError, KeyError, ValueError):
                lat = lng = None
            website = (s.get('website') or '').split(',')[0].strip()
            listed.append({'id': s['ID'], 'website': website if website.startswith('http') else None, 'name': s['Title'].strip(), 'type': category, 'address': s.get('street') or '',
                           'suburb': s.get('suburb') or '', 'postcode': str(s.get('postcode') or '').strip(),
                           'lat': lat, 'lng': lng, 'street': street_key(s.get('street'))})
    return listed


def load_centres(supabase):
    """Every centre registered as a daycare or kindergarten."""
    columns = ('service_approval_number,service_name,service_address,suburb,postcode,latitude,longitude,long_day_care,'
               + ','.join(KINDY_TICKS))
    found = []
    while True:
        page = (supabase.table('childcare_queensland').select(columns)
                .order('service_approval_number').range(len(found), len(found) + 999).execute().data)
        found += page
        if not page:
            break
    centres = [c for c in found if is_yes(c['long_day_care']) or any(is_yes(c[t]) for t in KINDY_TICKS)]
    for c in centres:
        c['street'] = street_key(c['service_address'])
        c['postcode'] = str(c['postcode'] or '').strip()
    return centres


def how_matched(service, centre):
    """(rank, how) with the surest match lowest, or None if they aren't the same centre."""
    if service['type'] == 'Long Day Care' and not is_yes(centre['long_day_care']):
        return None
    apart = (km(service['lat'], service['lng'], centre['latitude'], centre['longitude'])
             if service['lat'] and centre['latitude'] else None)
    same_postcode = service['postcode'] == centre['postcode']
    same_address = same_postcode and service['street'] and service['street'] == centre['street']
    if words(service['name']) == words(centre['service_name']) and (same_postcode or (apart is not None and apart < 2)):
        return (0 if same_address else 1), 'name'
    alike = same_name(service['name'], centre['service_name'], centre['suburb']) >= 0.5
    nearby = 1 if service['type'] == 'State Delivered Kindergarten' else 0.15   # km; remote schools are placed roughly
    if alike and (same_address or (apart is not None and apart < nearby)):
        return 2, 'address and name'
    if same_address:
        return 3, 'address'    # the centre has usually changed its name
    return None


def match(listed, centres):
    """Pairs each service with one centre, surest first, so a weak match can't take a centre that has a better one."""
    pairs = []
    for i, s in enumerate(listed):
        for c in centres:
            if s['postcode'] != c['postcode'] and not (
                    s['lat'] and c['latitude'] and abs(s['lat'] - c['latitude']) < 0.02):
                continue
            how = how_matched(s, c)
            if how:
                pairs.append((how[0], i, c['service_approval_number'], how[1]))
    matches, done = {}, set()
    for _, i, number, how in sorted(pairs):
        if i not in done and number not in matches:
            done.add(i)
            matches[number] = {'centre_id': number, 'finder_name': listed[i]['name'],
                               'finder_type': listed[i]['type'], 'matched_by': how}
    return list(matches.values()), [s for i, s in enumerate(listed) if i not in done]


def not_in_register(missed):
    """State school kindies to show on the map from the finder's own details. The daycares and sessional kindies that
    didn't match are left out, as most are already on the map under another name."""
    return [{'centre_id': f"FK-{s['id']}", 'finder_name': s['name'], 'finder_type': s['type'],
             'matched_by': 'not in register', 'address': s['address'], 'suburb': s['suburb'],
             'postcode': s['postcode'], 'latitude': s['lat'], 'longitude': s['lng'], 'website': s['website']}
            for s in missed if s['type'] == 'State Delivered Kindergarten'
            and s['lat'] and -29.5 < s['lat'] < -9 and 137.9 < s['lng'] < 154]


def main():
    from supabase import create_client
    supabase = create_client(*require_supabase_credentials())
    centres = load_centres(supabase)
    listed = fetch_listed()
    matches, missed = match(listed, centres)

    for category in MIN_LISTED:
        ours = [m for m in matches if m['finder_type'] == category]
        total = sum(s['type'] == category for s in listed)
        print(f'{category}: {len(ours)} of {total} matched')
    expected = sum(s['type'] != 'State Delivered Kindergarten' for s in listed)
    require_min_records([m for m in matches if m['finder_type'] != 'State Delivered Kindergarten'],
                        int(expected * MIN_MATCHED), 'Matches')

    extra = not_in_register(missed)
    print(f'{len(extra)} state school kindies are not in the register')

    if '--preview' in sys.argv:
        names = {c['service_approval_number']: c for c in centres}
        with open(sys.argv[sys.argv.index('--preview') + 1], 'w', newline='', encoding='utf-8-sig') as f:
            writer = csv.writer(f)
            writer.writerow(['centre_id', 'finder_name', 'finder_type', 'matched_by', 'register_name', 'suburb'])
            for m in matches:
                c = names[m['centre_id']]
                writer.writerow([*m.values(), c['service_name'], c['suburb']])
            for s in missed:
                writer.writerow(['', s['name'], s['type'], 'not matched', '', s['suburb']])
        return

    started = dt.datetime.now(dt.timezone.utc).isoformat()
    for rows in (matches, extra):      # saved separately, as every row in an upload needs the same columns
        for row in rows:
            row['updated_at'] = started
        for i in range(0, len(rows), 500):
            supabase.table(TABLE).upsert(rows[i:i + 500]).execute()
    supabase.table(TABLE).delete().lt('updated_at', started).execute()  # no longer on the finder
    print(f'✓ Saved {len(matches) + len(extra)} centres')


if __name__ == '__main__':
    main()
