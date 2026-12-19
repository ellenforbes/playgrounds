"""
Playgroup NSW scraper.

The site's "Find a playgroup" search stopped filtering by location (Dec 2026: it returns the
same six Sydney playgroups for every search), so instead of driving that page with Selenium
this reads every playgroup page listed in the site's sitemap, works out where each one is,
and keeps those within RADIUS_KM of CENTRE.

Coordinates are suburb-level: detail pages only carry a street address, so the suburb and
postcode are looked up with the site's own locations API.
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

MIN_EVENTS = 1  # fail the Action (and leave the table alone) if fewer are scraped
MAX_FAILED_FRACTION = 0.1  # ...or if more than this share of playgroup pages failed to load

BASE_URL = "https://www.playgroupnsw.org.au"
SITEMAP_URL = f"{BASE_URL}/playgroup-sitemap.xml"
LOOKUP_URL = f"{BASE_URL}/wp-json/locations/v1/location_lookup"

CENTRE = (-32.312308, 151.459235)  # Lostock NSW 2311, as the site's location API gives it
RADIUS_KM = 100
WORKERS = 4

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
        if parts and parts[-1].lower() == 'australia':
            parts = parts[:-1]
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

    def scrape_playgroup(self, url):
        """Returns the rows (one per session) for one playgroup page, or [] if out of range."""
        soup = BeautifulSoup(self._get(url).content, 'html.parser')

        h1 = soup.find('h1')
        if not h1:
            return []
        name = h1.get_text(strip=True)
        if not name.lower().endswith('playgroup'):
            name += " Playgroup"

        location_text, locality, postcode, coords = self.parse_address(soup)
        if coords is None and (locality or postcode):
            coords = self.lookup_coords(locality, postcode)
        if coords is None or haversine_km(CENTRE, coords) > RADIUS_KM:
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

    def scrape_playgroups(self):
        urls = self.get_playgroup_urls()
        print(f"Found {len(urls)} playgroups in sitemap")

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
        print(f"Kept {groups} playgroups within {RADIUS_KM} km "
              f"({len(self.events)} sessions); {len(failed)} page(s) failed")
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
    scraper.scrape_playgroups()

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
