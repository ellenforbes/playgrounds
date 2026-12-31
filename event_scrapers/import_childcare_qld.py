"""
import_childcare_qld.py
──────────────────────────────────────────────────────────────────────────────
Downloads the ACECQA Queensland services CSV, finds each centre's location,
computes NQS scores, then truncates and reloads childcare_queensland.

Locations come from the Queensland Government's address data (see
qld_address_lookup.py). They're saved in geocode_cache with how exact they are:
exact and near ones are reused, rough ones are looked up again each time. To fix
one by hand, change its latitude and longitude in geocode_cache and set accuracy
to manual, and the importer will leave it alone.

To see what would move without changing anything:
    python import_childcare_qld.py --check moves.csv

Environment variables required:
    SUPABASE_URL   — your Supabase project URL
    SUPABASE_KEY   — your Supabase service role or anon key

Tables used:
    childcare_queensland  — main data table (truncated + reloaded each run)
    geocode_cache         — address → lat/lng, accuracy and matched_address
──────────────────────────────────────────────────────────────────────────────
"""

import csv
import io
import json
import os
import sys
import time
import urllib.request
import urllib.parse
from collections import Counter
from datetime import datetime
from supabase import create_client, Client
from qld_address_lookup import GOOD, km, locate
from scraper_guard import require_min_records

MIN_ROWS = 100  # fail the Action (and leave the table alone) if fewer rows are loaded

# ── Config ────────────────────────────────────────────────────────────────────

CSV_URL = (
    'https://www.acecqa.gov.au/sites/default/files/national-registers/'
    'services/Education-services-qld-export.csv'
)

NOMINATIM_URL   = 'https://nominatim.openstreetmap.org/search'
NOMINATIM_AGENT = 'PlaygroundFinderMap/1.0 (contact@yoursite.com.au)'
GEOCODE_DELAY   = 1.1   # seconds between Nominatim requests (rate limit: 1/s)

BATCH_SIZE      = 200   # rows per Supabase insert batch
TABLE_CHILDCARE = 'childcare_queensland'
TABLE_GEOCACHE  = 'geocode_cache'

# ── NQS rating → numeric score ────────────────────────────────────────────────

RATING_SCORE = {
    'Significant Improvement Required': 0,
    'Working Towards NQS':              1,
    'Meeting NQS':                      2,
    'Exceeding NQS':                    3,
    'Excellent':                        4,
}

def rating_to_score(value: str) -> int:
    return RATING_SCORE.get((value or '').strip(), 0)

def compute_score(row: dict) -> int:
    """Sum of QA1–QA7 ratings (max 28, or 32 if any area is Excellent)."""
    fields = [
        'QualityArea1Rating', 'QualityArea2Rating', 'QualityArea3Rating',
        'QualityArea4Rating', 'QualityArea5Rating', 'QualityArea6Rating',
        'QualityArea7Rating',
    ]
    return sum(rating_to_score(row.get(f, '')) for f in fields)

# ── CSV column → Supabase column mapping ─────────────────────────────────────

COL_MAP = {
    'ServiceApprovalNumber':                        'service_approval_number',
    'Provider Approval Number':                     'provider_approval_number',
    'ServiceName':                                  'service_name',
    'ProviderLegalName':                            'provider_legal_name',
    'ServiceType':                                  'service_type',
    'ServiceAddress':                               'service_address',
    'Suburb':                                       'suburb',
    'State':                                        'state',
    'Postcode':                                     'postcode',
    'Conditions on Approval':                       'conditions_on_approval',
    'NumberOfApprovedPlaces':                       'number_of_approved_places',
    'ServiceApprovalGrantedDate':                   'service_approval_granted_date',
    'QualityArea1Rating':                           'quality_area_1_rating',
    'QualityArea2Rating':                           'quality_area_2_rating',
    'QualityArea3Rating':                           'quality_area_3_rating',
    'QualityArea4Rating':                           'quality_area_4_rating',
    'QualityArea5Rating':                           'quality_area_5_rating',
    'QualityArea6Rating':                           'quality_area_6_rating',
    'QualityArea7Rating':                           'quality_area_7_rating',
    'OverallRating':                                'overall_rating',
    'RatingsIssued':                                'ratings_issued',
    'Long Day Care':                                'long_day_care',
    'Preschool/Kindergarten - Part of a School':    'preschool_kindergarten_part_of_school',
    'Preschool/Kindergarten - Stand alone':         'preschool_kindergarten_stand_alone',
    'Outside school Hours Care - After School':     'outside_school_hours_care_after_school',
    'Outside school Hours Care - Before School':    'outside_school_hours_care_before_school',
    'Outside school Hours Care - Vacation Care':    'outside_school_hours_care_vacation_care',
    'Other':                                        'other',
    'Temporarily Closed':                           'temporarily_closed',
}

# ── Geocoding ─────────────────────────────────────────────────────────────────

def make_address_key(row: dict) -> str:
    addr    = (row.get('ServiceAddress') or '').strip().lower()
    suburb  = (row.get('Suburb')         or '').strip().lower()
    postcode = (row.get('Postcode')      or '').strip()
    return f"{addr}|{suburb}|{postcode}"

def nominatim(address: str, suburb: str, state: str, postcode: str) -> tuple:
    """Last resort for a new address. Returns (lat, lng, accuracy), or None."""
    for query, accuracy in [
        (f"{address}, {suburb} {state} {postcode}, Australia", 'old'),
        (f"{suburb} {state} {postcode}, Australia", 'suburb'),
    ]:
        params = urllib.parse.urlencode({'q': query, 'format': 'json', 'limit': '1', 'countrycodes': 'au'})
        req    = urllib.request.Request(f"{NOMINATIM_URL}?{params}", headers={'User-Agent': NOMINATIM_AGENT})
        try:
            time.sleep(GEOCODE_DELAY)
            with urllib.request.urlopen(req, timeout=10) as resp:
                results = json.loads(resp.read().decode())
            if results:
                return float(results[0]['lat']), float(results[0]['lon']), accuracy
        except Exception as e:
            print(f"  ⚠ Nominatim error for '{query}': {e}")
    return None

def find_locations(csv_rows: list, cache: dict) -> dict:
    """Look up every address without a good location. Returns {address_key: (lat, lng, accuracy, matched)}."""
    todo = {}
    for row in csv_rows:
        key = make_address_key(row)
        if key not in cache or cache[key][2] not in GOOD:
            todo[key] = (row.get('ServiceAddress', ''), row.get('Suburb', ''), (row.get('Postcode') or '').strip())
    print(f"  {len(todo)} addresses to look up")

    try:
        found = locate(todo, cache) if todo else {}
    except Exception as e:      # e.g. the service is down: keep the saved locations and try again next time
        if '--check' in sys.argv:
            raise
        print(f"  ⚠ Queensland address service not available, keeping saved locations: {e}")
        found = {}

    for key, (address, suburb, postcode) in todo.items():
        if key not in found and key not in cache:
            place = nominatim(address, suburb, 'QLD', postcode)
            if place:
                found[key] = (*place, None)

    counts = Counter(place[2] for place in found.values())
    print("  Found: " + (", ".join(f"{name} {n}" for name, n in counts.most_common()) or "nothing new"))
    return found

# ── Supabase helpers ──────────────────────────────────────────────────────────

def load_geocode_cache(supabase: Client) -> dict:
    """Load all cached geocodes into a dict keyed by address_key."""
    cache = {}
    # Paginate through entire cache table
    page_size = 1000
    offset    = 0
    while True:
        rows = (
            supabase.table(TABLE_GEOCACHE)
            .select('*')
            .order('id')
            .range(offset, offset + page_size - 1)
            .execute()
        ).data
        for row in rows:
            cache[row['address_key']] = (row['latitude'], row['longitude'], row.get('accuracy'))
        if len(rows) < page_size:
            break
        offset += page_size
    print(f"  Loaded {len(cache)} entries from geocode cache")
    return cache

def save_geocode_cache(supabase: Client, new_entries: list):
    """Upsert new geocode entries into cache table."""
    if not new_entries:
        return
    for i in range(0, len(new_entries), BATCH_SIZE):
        supabase.table(TABLE_GEOCACHE).upsert(
            new_entries[i:i + BATCH_SIZE],
            on_conflict='address_key'
        ).execute()
    print(f"  Saved {len(new_entries)} locations")

def insert_childcare(supabase: Client, rows: list):
    """Truncate table then insert all rows in batches."""
    require_min_records(rows, MIN_ROWS, "QLD childcare services")
    print(f"\nTruncating {TABLE_CHILDCARE}...")
    supabase.table(TABLE_CHILDCARE).delete().neq('id', 0).execute()

    print(f"Inserting {len(rows)} rows in batches of {BATCH_SIZE}...")
    total = 0
    for i in range(0, len(rows), BATCH_SIZE):
        batch = rows[i:i + BATCH_SIZE]
        supabase.table(TABLE_CHILDCARE).insert(batch).execute()
        total += len(batch)
        print(f"  ✓ {total}/{len(rows)}")
    print(f"Insert complete.")

# ── Main ──────────────────────────────────────────────────────────────────────

def write_moves(path: str, csv_rows: list, cache: dict, found: dict):
    """List what would change, biggest moves first."""
    moves = []
    for row in csv_rows:
        key = make_address_key(row)
        old, new = cache.get(key), found.get(key)
        if new and not old:
            distance = None
        elif new and km(*old[:2], *new[:2]) >= 0.1:
            distance = round(km(*old[:2], *new[:2]), 1)
        else:
            continue
        link = lambda place: f"https://www.google.com/maps?q={place[0]},{place[1]}" if place else ''
        moves.append([distance, row['ServiceName'], row['ServiceAddress'], row['Suburb'], row['Postcode'],
                      new[2], new[3] or '', link(old), link(new), row['ServiceApprovalNumber']])
    moves.sort(key=lambda m: -(m[0] if m[0] is not None else 1e9))
    with open(path, 'w', newline='', encoding='utf-8-sig') as f:
        writer = csv.writer(f)
        writer.writerow(['moved_km', 'service_name', 'address', 'suburb', 'postcode', 'accuracy',
                         'matched_address', 'old_pin', 'new_pin', 'service_approval_number'])
        writer.writerows(moves)
    print(f"  {len(moves)} moves of 100 m or more written to {path}")

def main():
    print("=" * 65)
    print("ACECQA QLD Childcare Import")
    print(f"Started: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("=" * 65)

    # ── Supabase client ───────────────────────────────────────────────────────
    supabase_url = os.environ['SUPABASE_URL']
    supabase_key = os.environ['SUPABASE_KEY']
    supabase: Client = create_client(supabase_url, supabase_key)

    # ── Download CSV ──────────────────────────────────────────────────────────
    print(f"\nDownloading CSV from ACECQA...")
    req = urllib.request.Request(CSV_URL, headers={'User-Agent': NOMINATIM_AGENT})
    with urllib.request.urlopen(req, timeout=30) as resp:
        raw = resp.read().decode('utf-8-sig')   # strip BOM if present
    print(f"  Downloaded {len(raw):,} bytes")

    reader   = csv.DictReader(io.StringIO(raw))
    csv_rows = list(reader)
    print(f"  Parsed {len(csv_rows):,} rows")

    # ── Find locations ────────────────────────────────────────────────────────
    print("\nFinding locations...")
    geo_cache = load_geocode_cache(supabase)
    found     = find_locations(csv_rows, geo_cache)

    if '--check' in sys.argv:
        write_moves(sys.argv[sys.argv.index('--check') + 1], csv_rows, geo_cache, found)
        return

    locations = {**geo_cache, **found}

    # ── Build output rows ─────────────────────────────────────────────────────
    print("\nProcessing rows...")
    output_rows = []

    for raw_row in csv_rows:
        # Map CSV columns → Supabase columns
        row = {}
        for csv_col, db_col in COL_MAP.items():
            val = raw_row.get(csv_col, '').strip()
            row[db_col] = val if val else None

        # Coerce integer fields
        for int_field in ('number_of_approved_places',):
            try:
                row[int_field] = int(row[int_field]) if row[int_field] else None
            except (ValueError, TypeError):
                row[int_field] = None

        # Coerce date fields
        for date_field in ('service_approval_granted_date',):
            val = row.get(date_field)
            if val:
                for fmt in ('%d/%m/%Y', '%Y-%m-%d', '%d-%m-%Y'):
                    try:
                        row[date_field] = datetime.strptime(val, fmt).date().isoformat()
                        break
                    except ValueError:
                        continue
                else:
                    row[date_field] = None

        # Compute NQS score
        row['score'] = compute_score(raw_row)

        place = locations.get(make_address_key(raw_row))
        row['latitude'], row['longitude'] = place[:2] if place else (None, None)
        output_rows.append(row)

    print(f"  Without a location: {sum(row['latitude'] is None for row in output_rows)}")

    # ── Save locations ────────────────────────────────────────────────────────
    print("\nSaving locations...")
    save_geocode_cache(supabase, [
        {'address_key': key, 'latitude': lat, 'longitude': lng, 'accuracy': accuracy, 'matched_address': matched}
        for key, (lat, lng, accuracy, matched) in found.items()
    ])

    # ── Truncate + insert childcare table ─────────────────────────────────────
    insert_childcare(supabase, output_rows)

    print("\n" + "=" * 65)
    print("IMPORT COMPLETE")
    print(f"Finished: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print(f"Total rows imported: {len(output_rows):,}")
    print("=" * 65)


if __name__ == '__main__':
    main()
