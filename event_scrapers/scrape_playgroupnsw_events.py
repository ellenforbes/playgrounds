"""
Playgroup NSW scraper.

The site's "Find a playgroup" search stopped filtering by location (Dec 2026: it returns the
same six Sydney playgroups for every search), so instead of driving that page with Selenium
this reads every playgroup page listed in the site's sitemap and works out where each one is.
All of NSW is kept; set RADIUS_KM to keep only those within that distance of CENTRE.

Coordinates: detail pages only carry a street address. It is geocoded with OpenStreetMap's
Nominatim (street-level, usually the street rather than the exact building); if that fails, the
suburb centre from the site's own locations API is used. Each saved location records which
("precision": "street" or "suburb"). Nominatim allows 1 request/second and asks for results
to be cached, which playgroupnsw_locations.json does: each address is only looked up once.

playgroupnsw_locations.json remembers where every playgroup is, so suburbs are only looked up
for new or changed addresses (and, when RADIUS_KM is set, pages known to be outside it are
skipped). Playgroups rarely move, but to rebuild the file from scratch run:  python scrape_playgroupnsw_events.py --refresh-locations --dry-run
"""
import json
import math
import os
import re
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta
from urllib.parse import parse_qs, unquote_plus, urlparse

import requests
from bs4 import BeautifulSoup

from scraper_guard import require_min_records, require_supabase_credentials

MIN_EVENTS = 100  # fail the Action (and leave the table alone) if fewer are scraped (~500 expected)
MAX_FAILED_FRACTION = 0.1  # ...or if more than this share of playgroup pages failed to load

BASE_URL = "https://www.playgroupnsw.org.au"
SITEMAP_URL = f"{BASE_URL}/playgroup-sitemap.xml"
LOOKUP_URL = f"{BASE_URL}/wp-json/locations/v1/location_lookup"

CENTRE = (-32.312308, 151.459235)  # Lostock NSW 2311, as the site's location API gives it
RADIUS_KM = None  # None = all of NSW; e.g. 100 = only playgroups within 100 km of CENTRE
WORKERS = 4
NOMINATIM_URL = "https://nominatim.openstreetmap.org/search"
NOMINATIM_HEADERS = {'User-Agent': 'playground-event-scraper/1.0 (playgroup map)'}
NOMINATIM_INTERVAL = 1.1  # seconds between requests (usage policy: max 1/second)
MAX_STREET_OFFSET_KM = 15  # reject a geocode this far from the suburb centre (wrong match)
AREA_TYPES = {'suburb', 'city', 'town', 'village', 'hamlet', 'locality', 'postcode',
              'administrative', 'county', 'state', 'island', 'neighbourhood', 'quarter'}
LOCATION_CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'playgroupnsw_locations.json')

HEADERS = {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                  '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-AU,en;q=0.9',
}

DAYS = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']


def haversine_km(a, b):
    lat1, lon1, lat2, lon2 = map(math.radians, (*a, *b))
    h = (math.sin((lat2 - lat1) / 2) ** 2
         + math.cos(lat1) * math.cos(lat2) * math.sin((lon2 - lon1) / 2) ** 2)
    return 6371 * 2 * math.asin(math.sqrt(h))


class PlaygroupScraper:
    def __init__(self):
        self.events = []
        self._local = threading.local()
        self._coord_cache = {}
        self._cache_lock = threading.Lock()
        self.locations = {}  # url -> {"address", "lat", "lon", "precision", "distance_km"}
        self._nominatim_lock = threading.Lock()
        self._last_nominatim = 0.0

    # ---------- HTTP ----------
    def _session(self):
        if not hasattr(self._local, 'session'):
            s = requests.Session()
            s.headers.update(HEADERS)
            self._local.session = s
        return self._local.session

    def _get(self, url, **kwargs):
        for attempt in range(3):
            try:
                r = self._session().get(url, timeout=30, **kwargs)
                r.raise_for_status()
                return r
            except requests.RequestException:
                if attempt == 2:
                    raise
                time.sleep(2 * (attempt + 1))

    # ---------- parsing ----------
    def parse_time_to_datetime(self, day_name, time_info):
        """Next occurrence of the day/time in e.g. 'Weekly (Tuesday) at 9:30 AM'."""
        text = f"{day_name} {time_info}".lower()
        target_day = next((d for d in DAYS if d in text), None)
        m = re.search(r'(\d{1,2}):(\d{2})\s*(AM|PM)', time_info, re.IGNORECASE)
        if not target_day or not m:
            return None

        hour, minute, period = int(m.group(1)), int(m.group(2)), m.group(3).upper()
        if period == 'PM' and hour != 12:
            hour += 12
        elif period == 'AM' and hour == 12:
            hour = 0

        now = datetime.now()
        days_ahead = (DAYS.index(target_day) - now.weekday()) % 7
        candidate = (now + timedelta(days=days_ahead)).replace(
            hour=hour, minute=minute, second=0, microsecond=0)
        if candidate < now:
            candidate += timedelta(days=7)
        return candidate

    def get_playgroup_urls(self):
        r = self._get(SITEMAP_URL)
        urls = re.findall(r'<loc>\s*([^<\s]+/playgroup/[^<\s]+)\s*</loc>', r.text)
        return sorted(set(urls))

    def parse_address(self, soup):
        """Returns (location_text, locality, postcode, coords_or_None) from the Directions link."""
        link = soup.select_one("a[href*='google.com/maps/dir']")
        if not link:
            return None, None, None, None
        dest = parse_qs(urlparse(link['href']).query).get('destination', [''])[0]
        dest = unquote_plus(dest).strip()

        coords = re.fullmatch(r'\s*(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)\s*', dest)
        if coords:
            return None, None, None, (float(coords.group(1)), float(coords.group(2)))

        # e.g. "Arthur St, RUTHERFORD, NSW, 2320, Australia"
        parts = [p.strip() for p in dest.split(',')
                 if p.strip() and p.strip().lower() not in ('null', 'none', '&')]
        if parts and re.fullmatch(r'austr\w*', parts[-1], re.I):  # also catches typos ("Austrlia")
            parts = parts[:-1]
        # "Minto NSW 2566" or "Wee Waa NSW 2388" in one part: split into locality / state / postcode
        if parts:
            m = re.fullmatch(r'(.*?)\s*\b(NSW|ACT|QLD|VIC)\b\s*(\d{4})?', parts[-1], re.I)
            if m and m.group(1):
                parts[-1:] = [m.group(1), m.group(2)] + ([m.group(3)] if m.group(3) else [])
        postcode = parts.pop() if parts and re.fullmatch(r'\d{4}', parts[-1]) else None
        if parts and parts[-1].upper() in ('NSW', 'ACT', 'QLD', 'VIC'):
            parts.pop()
        locality = parts[-1] if parts else None
        location_text = ', '.join(parts) if parts else dest
        return location_text, locality, postcode, None

    def lookup_coords(self, locality, postcode):
        """Suburb centroid from the site's locations API (cached)."""
        key = ((locality or '').upper(), postcode or '')
        with self._cache_lock:
            if key in self._coord_cache:
                return self._coord_cache[key]

        coords = None
        for query in filter(None, [locality, postcode]):
            try:
                rows = self._get(LOOKUP_URL, params={'query': query, 'limit': 20}).json()
            except (requests.RequestException, ValueError):
                continue
            if not isinstance(rows, list) or not rows:
                continue
            exact = [r for r in rows
                     if (not postcode or r.get('postcode') == postcode)
                     and (not locality or r.get('locality', '').upper() == locality.upper())]
            same_pc = [r for r in rows if postcode and r.get('postcode') == postcode]
            best = (exact or same_pc or ([] if postcode else rows))
            if best:
                coords = (float(best[0]['latitude']), float(best[0]['longitude']))
                break

        with self._cache_lock:
            self._coord_cache[key] = coords
        return coords

    # ---------- geocoding ----------
    @staticmethod
    def address_candidates(location_text, locality):
        """Search strings to try for an address, most specific first."""
        if not location_text:
            return []
        parts = [p.strip() for p in location_text.split(',') if p.strip()]
        # Drop shop / level / unit / suite prefixes: "shop 4012, L4, Westpoint, 17 Patrick St"
        unit = re.compile(r'^(shop|level|lvl|l\d+|unit|suite|lot|building|bldg|room)\b', re.I)
        cleaned = []
        for p in parts:
            m = re.match(unit.pattern + r'\s*[\w-]*/(?=\d)', p, re.I)
            if m:                      # "Level 1/405 Crown Street" -> "405 Crown Street"
                cleaned.append(p[m.end():])
            elif not unit.match(p):    # "shop 4012", "L4" on their own: drop
                cleaned.append(p)
        # "Westpoint, 17 Patrick Street, Blacktown": start from the part with a street number
        numbered = next((i for i, p in enumerate(cleaned) if re.match(r'^\d', p)), None)
        if numbered:
            cleaned = cleaned[numbered:]

        # Tidy the street part: "Luna Apartments 22 Hudson St" -> "22 Hudson St",
        # "2/2150 Bentley Road" -> "2150 Bentley Road", "1-5 Solent Circuit" -> "1 Solent Circuit",
        # "17 Bent St opp the centre" -> "17 Bent St"
        if cleaned:
            first = re.split(r'\s+(?:opp\.?|opposite|next to|near|behind|via)\s+', cleaned[0], flags=re.I)[0]
            m = re.search(r'\b[a-z]?\d[\w-]*(?:/\d[\w-]*)?\s+[A-Za-z]', first, re.I)
            if m and m.start() > 0 and not re.match(r'^(?:cnr|crn|corner)', first, re.I):
                first = first[m.start():]
            first = re.sub(r'^[a-z]?\d+[a-z]?/', '', first, flags=re.I)        # unit/number
            first = re.sub(r'^(\d+[a-z]?)-\d+[a-z]?\b', r'\1', first, flags=re.I)  # number range
            tidy = [first] + cleaned[1:]
        else:
            tidy = []

        candidates = []
        for c in (parts, cleaned, tidy):
            if c:
                candidates.append(', '.join(c))
        # "Cnr The Parkway and Arnold Janssen Drive", "Levuka & Cumberland Sts": each street alone
        m = re.match(r'^(?:(?:cnr|crn|corner)\.?(?:\s+of)?\s+)?(.+?)\s+(?:and|&)\s+(.+)$',
                     tidy[0] if tidy else '', re.I)
        if m and locality:
            a, b = m.group(1).strip(), m.group(2).strip()
            suffix = re.search(r'\b(sts|streets|rds|roads|aves|avenues)$', b, re.I)
            if suffix:  # "Levuka & Cumberland Sts" -> "Levuka St", "Cumberland St"
                single = {'sts': 'St', 'streets': 'Street', 'rds': 'Rd', 'roads': 'Road',
                          'aves': 'Ave', 'avenues': 'Avenue'}[suffix.group(1).lower()]
                b = b[:suffix.start()].strip() + ' ' + single
                if not re.search(r'\b(st|street|rd|road|ave|avenue|dr|drive|pde|parade|cres|crescent)$', a, re.I):
                    a = f"{a} {single}"
            candidates += [f"{a}, {locality}", f"{b}, {locality}"]
        # Last resort: drop leading parts ("1439 Charles Sturt University, Panorama Ave, Bathurst"
        # -> "Panorama Ave, Bathurst"), keeping at least a street and the suburb
        for i in range(1, len(cleaned) - 1):
            candidates.append(', '.join(cleaned[i:]))
        seen, out = set(), []
        for c in candidates:
            if c.lower() not in seen:
                seen.add(c.lower())
                out.append(c)
        return out

    def nominatim(self, query=None, **structured):
        with self._nominatim_lock:  # one request at a time, at most one per second
            wait = self._last_nominatim + NOMINATIM_INTERVAL - time.time()
            if wait > 0:
                time.sleep(wait)
            try:
                params = {'format': 'jsonv2', 'limit': 1, 'countrycodes': 'au,nf'}  # nf = Norfolk Is.
                if query:
                    params['q'] = f"{query}, NSW, Australia"
                else:
                    params.update(structured, country='Australia')
                r = requests.get(NOMINATIM_URL, headers=NOMINATIM_HEADERS, timeout=30, params=params)
                r.raise_for_status()
                return r.json()
            except (requests.RequestException, ValueError):
                return []
            finally:
                self._last_nominatim = time.time()

    def geocode_street(self, location_text, locality, suburb_coords, postcode=None):
        candidates = self.address_candidates(location_text, locality)
        attempts = [{'query': q} for q in candidates]
        # OSM sometimes files a street under a neighbouring suburb: street + postcode finds those
        if postcode and candidates:
            street = candidates[-1].rsplit(',', 1)[0] if ',' in candidates[-1] else candidates[-1]
            attempts.append({'street': street, 'postalcode': postcode})
        for attempt in attempts:
            results = self.nominatim(**attempt)
            if not results:
                continue
            hit = results[0]
            if hit.get('type') in AREA_TYPES or hit.get('category') == 'boundary':
                continue  # only matched the suburb/town itself: no better than what we have
            coords = (float(hit['lat']), float(hit['lon']))
            if suburb_coords and haversine_km(coords, suburb_coords) > MAX_STREET_OFFSET_KM:
                continue  # same street name in another town
            return coords
        return None

    def locate(self, url, location_text, locality, postcode, link_coords):
        """Returns (coords, precision), reusing the saved location when the address is unchanged."""
        if link_coords:
            return link_coords, 'exact'
        known = self.locations.get(url)
        if (known and known.get('precision') and known.get('lat') is not None
                and known.get('address') == location_text):
            return (known['lat'], known['lon']), known['precision']

        suburb = self.lookup_coords(locality, postcode) if (locality or postcode) else None
        street = self.geocode_street(location_text, locality, suburb, postcode)
        if street:
            return street, 'street'
        if suburb:
            return suburb, 'suburb'
        return None, None

    def scrape_playgroup(self, url):
        """Returns the rows (one per session) for one playgroup page, or [] if out of range."""
        soup = BeautifulSoup(self._get(url).content, 'html.parser')

        h1 = soup.find('h1')
        if not h1:
            return []
        name = h1.get_text(strip=True)
        if not name.lower().endswith('playgroup'):
            name += " Playgroup"

        location_text, locality, postcode, link_coords = self.parse_address(soup)
        coords, precision = self.locate(url, location_text, locality, postcode, link_coords)

        self.locations[url] = {
            'address': location_text,
            'lat': coords[0] if coords else None,
            'lon': coords[1] if coords else None,
            'precision': precision,
            'distance_km': round(haversine_km(CENTRE, coords), 1) if coords else None,
        }
        if coords is None or not self.in_range(coords):
            return []

        base = {
            'name': name,
            'location': location_text or 'N/A',
            'url': url,
            'latitude': coords[0],
            'longitude': coords[1],
        }

        rows = []
        for series in soup.select('.series-list > div'):
            day_tag = series.find('strong')
            time_tag = series.select_one('.bg-primary div')
            if not time_tag:
                continue
            day_name = day_tag.get_text(strip=True) if day_tag else ''
            time_info = time_tag.get_text(strip=True)
            dt = self.parse_time_to_datetime(day_name, time_info)
            rows.append({**base, 'date_readable': time_info,
                         'datetime': dt.isoformat() if dt else None})

        return rows or [{**base, 'date_readable': 'N/A', 'datetime': None}]

    def load_locations(self):
        try:
            with open(LOCATION_CACHE, encoding='utf-8') as f:
                self.locations = json.load(f)
        except (FileNotFoundError, ValueError):
            self.locations = {}

    def save_locations(self, current_urls):
        keep = {u: self.locations[u] for u in sorted(self.locations) if u in current_urls}
        with open(LOCATION_CACHE, 'w', encoding='utf-8') as f:
            json.dump(keep, f, indent=1, ensure_ascii=False)
            f.write('\n')

    @staticmethod
    def in_range(coords):
        return RADIUS_KM is None or haversine_km(CENTRE, coords) <= RADIUS_KM

    def is_known_out_of_range(self, url):
        loc = self.locations.get(url)
        return bool(loc and loc.get('lat') is not None
                    and not self.in_range((loc['lat'], loc['lon'])))

    def scrape_playgroups(self, refresh_locations=False):
        all_urls = self.get_playgroup_urls()
        print(f"Found {len(all_urls)} playgroups in sitemap")

        if not refresh_locations:
            self.load_locations()
        urls = [u for u in all_urls if not self.is_known_out_of_range(u)]
        if RADIUS_KM is not None:
            print(f"Skipping {len(all_urls) - len(urls)} known to be over {RADIUS_KM} km away; "
                  f"fetching {len(urls)}")

        failed = []

        def work(url):
            try:
                return self.scrape_playgroup(url)
            except Exception as e:  # one bad page shouldn't sink the run
                failed.append(url)  # list.append is thread-safe
                print(f"Error scraping {url}: {e}")
                return []

        with ThreadPoolExecutor(max_workers=WORKERS) as pool:
            for rows in pool.map(work, urls):
                self.events.extend(rows)

        groups = len({e['url'] for e in self.events})
        precisions = {}
        for u in {e['url'] for e in self.events}:
            p = self.locations.get(u, {}).get('precision')
            precisions[p] = precisions.get(p, 0) + 1
        print(f"Locations: {precisions}")
        area = "in NSW" if RADIUS_KM is None else f"within {RADIUS_KM} km"
        print(f"Kept {groups} playgroups {area} "
              f"({len(self.events)} sessions); {len(failed)} page(s) failed")
        self.save_locations(set(all_urls))
        if urls and len(failed) / len(urls) > MAX_FAILED_FRACTION:
            sys.exit(f"❌ Playgroup NSW: {len(failed)} of {len(urls)} pages failed to load. "
                     f"Not updating Supabase - the site may be blocking the scraper.")

    # ---------- output ----------
    def save_to_json(self, filename='playgroupnsw_events.json'):
        with open(filename, 'w', encoding='utf-8') as f:
            json.dump(self.events, f, indent=2, ensure_ascii=False)
        print(f"Saved {len(self.events)} sessions to {filename}")

    def upload_to_supabase(self, supabase_url, supabase_key, table='playgroups_nsw'):
        from supabase import create_client

        require_min_records(self.events, MIN_EVENTS, "Playgroup NSW")

        columns = ['name', 'date_readable', 'datetime', 'location', 'url', 'latitude', 'longitude']
        clean = [{k: e.get(k) for k in columns} for e in self.events]

        supabase = create_client(supabase_url, supabase_key)
        print(f"Clearing existing records from {table}...")
        supabase.table(table).delete().neq('name', '').execute()
        print(f"Inserting {len(clean)} new records...")
        supabase.table(table).insert(clean).execute()
        print(f"Uploaded {len(clean)} records to {table}")


def main():
    scraper = PlaygroupScraper()
    print("Starting scraper...")
    scraper.scrape_playgroups(refresh_locations='--refresh-locations' in sys.argv)

    if '--dry-run' in sys.argv:
        scraper.save_to_json()
        return

    supabase_url = os.getenv('SUPABASE_URL')
    supabase_key = os.getenv('SUPABASE_KEY')
    if not supabase_url or not supabase_key:
        require_supabase_credentials()
        return

    print("\nUploading to Supabase...")
    scraper.upload_to_supabase(supabase_url, supabase_key)
    print("\nScript completed successfully!")


if __name__ == "__main__":
    main()
