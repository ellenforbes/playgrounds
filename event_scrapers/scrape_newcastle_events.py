from bs4 import BeautifulSoup
import json
import time
from datetime import datetime
from typing import List, Dict
import re
import os
from selenium import webdriver
from selenium.webdriver.chrome.options import Options
from supabase import create_client, Client
from scraper_guard import require_min_records, require_supabase_credentials

MIN_EVENTS = 1  # fail the Action (and leave the table alone) if fewer are scraped

# Venue mapping with coordinates
VENUE_COORDINATES = {
    'Newcastle City Library': {'latitude': -32.9293162, 'longitude': 151.7724648},
    'Wallsend Library': {'latitude': -32.9020955, 'longitude': 151.665831},
    'Beresfield Library': {'latitude': -32.8025423, 'longitude': 151.6562699},  # 34 Lawson Ave (OSM)
}

class NewcastleEventsScraper:
    def __init__(self, delay=1):
        self.base_url = "https://www.newcastlelibraries.com.au"
        self.events_path = "/what-s-on/what-s-on-events-calendar"
        self.events_url = f"{self.base_url}{self.events_path}"
        # The site sits behind Cloudflare, which 403s plain HTTP requests from GitHub's
        # runners, so pages are loaded in an ordinary headless Chrome instead.
        self.driver = None
        self.delay = delay

        self.family_keywords = [
            'family', 'toddler', 'babies', 'baby', 'bubs', 'bubba', 'mummabubba',
            'kids', 'teen', 'art starter', 'art play', 'art explorers', 'storytime',
            'rhymetime', 'dungeons', 'lego', 'code', 'stem', 'steam', 'children',
            'school holiday', 'playgroup', 'rock', 'rhyme', 'story stomp'
        ]

    def _start_driver(self):
        options = Options()
        options.add_argument('--headless=new')
        options.add_argument('--disable-gpu')
        options.add_argument('--no-sandbox')
        options.add_argument('--disable-dev-shm-usage')
        options.add_argument('--window-size=1920,1080')
        self.driver = webdriver.Chrome(options=options)
        self.driver.set_page_load_timeout(60)

    def close(self):
        if self.driver:
            self.driver.quit()
            self.driver = None

    def fetch_html(self, url: str) -> str:
        """Load a page in headless Chrome and return its HTML; raise if Cloudflare blocks it."""
        if self.driver is None:
            self._start_driver()
        self.driver.get(url)

        # A Cloudflare JavaScript check ("Just a moment...") clears itself after a few seconds
        for _ in range(20):
            if 'just a moment' not in self.driver.title.lower():
                break
            time.sleep(1)

        title = self.driver.title
        html = self.driver.page_source
        blocked_markers = ('just a moment', 'attention required', 'access denied',
                           'you have been blocked', '403 forbidden')
        if any(m in title.lower() for m in blocked_markers) or 'cf-error-details' in html:
            raise RuntimeError(f"Blocked by Cloudflare at {url} (page title: {title!r})")
        return html

    def is_family_event(self, title: str) -> bool:
        return any(keyword in title.lower() for keyword in self.family_keywords)

    def get_event_urls(self) -> List[str]:
        try:
            soup = BeautifulSoup(self.fetch_html(self.events_url), 'html.parser')
            urls = set()
            for link in soup.find_all('a', href=True):
                href = link['href']
                if f'{self.events_path}/' in href:
                    full_url = f"{self.base_url}{href}" if href.startswith('/') else href
                    urls.add(full_url)
            return sorted(list(urls))
        except Exception as e:
            print(f"Error fetching event URLs: {e}")
            return []

    def extract_calendar_dates(self, soup) -> List[Dict]:
        dates = []
        for div in soup.find_all('div', class_='added-event'):
            date_str = div.get('data-date')
            time_str = div.get('data-title', '')
            link_str = div.get('data-link', '')
            if not date_str:
                continue
            try:
                day, month, year = map(int, date_str.split('-'))
                date_obj = datetime(year, month, day)
                dates.append({
                    'raw': date_str,
                    'formatted': date_obj.strftime('%A %d %B %Y'),
                    'datetime': date_obj.isoformat(),
                    'time': time_str,
                    'link': link_str
                })
            except:
                continue
        return dates

    def extract_panel_dates(self, soup) -> List[Dict]:
        dates = []
        ul = soup.find('ul', class_='event-additional-dates')
        if not ul:
            return dates
        for li in ul.find_all('li'):
            date_span = li.find('span', class_='performances-date')
            time_span = li.find('span', class_='performances-time')
            if not date_span:
                continue
            date_text = date_span.get_text(strip=True)
            time_text = time_span.get_text(strip=True) if time_span else ''
            try:
                date_obj = datetime.strptime(date_text, '%A %d %B %Y')
                raw = date_obj.strftime('%d-%m-%Y')
                dates.append({
                    'raw': raw,
                    'formatted': date_text,
                    'datetime': date_obj.isoformat(),
                    'time': time_text,
                    'link': ''
                })
            except:
                continue
        return dates

    def scrape_event_details(self, event_url: str) -> Dict:
        try:
            soup = BeautifulSoup(self.fetch_html(event_url), 'html.parser')

            event = {'url': event_url, 'title': '', 'dates': [], 'location': ''}

            # Title
            title_tag = soup.find('h1')
            if title_tag:
                event['title'] = title_tag.get_text(strip=True)

            # Dates
            event['dates'] = self.extract_calendar_dates(soup) or self.extract_panel_dates(soup)

            # Look for location in structured data (dl/dt/dd)
            dl_tags = soup.find_all('dl')
            for dl in dl_tags:
                for dt, dd in zip(dl.find_all('dt'), dl.find_all('dd')):
                    label = dt.get_text(strip=True).lower()
                    value = dd.get_text(strip=True)
                    if 'location' in label or 'where' in label or 'venue' in label:
                        event['location'] = value

            # Alternative selectors
            if not event['location']:
                divs = soup.find_all('div', class_=re.compile(r'field|event|info|detail', re.I))
                for div in divs:
                    label_tag = div.find(['dt', 'label', 'strong', 'span'], class_=re.compile(r'label|title', re.I))
                    if label_tag:
                        label = label_tag.get_text(strip=True).lower()
                        value_tag = div.find(['dd', 'span', 'div', 'p'])
                        if value_tag and value_tag != label_tag:
                            value = value_tag.get_text(strip=True)
                            if ('location' in label or 'where' in label) and not event['location']:
                                event['location'] = value

            # Fallback from title
            if not event['location'] and event['title']:
                match = re.search(r'-\s*([^-]+Library)', event['title'])
                if match:
                    event['location'] = match.group(1).strip()

            return event
        except Exception as e:
            print(f"Error loading {event_url}: {e}")
            return {'url': event_url, 'error': 'Failed to load'}

    def parse_time_to_datetime(self, date_str, time_str):
        if not date_str or not time_str:
            return date_str
        try:
            date_obj = datetime.fromisoformat(date_str)
            start_time = time_str.split('-')[0].strip()
            for fmt in ['%I:%M %p', '%H:%M', '%I:%M%p']:
                try:
                    t = datetime.strptime(start_time, fmt)
                    return date_obj.replace(hour=t.hour, minute=t.minute).isoformat()
                except:
                    continue
            return date_str
        except:
            return date_str

    def expand_event_dates(self, event, filter_past=True) -> List[Dict]:
        today = datetime.now().replace(hour=0, minute=0)
        expanded = []
        location = (event.get('location') or '').strip()

        for d in event.get('dates', []):
            if filter_past and d.get('datetime') and datetime.fromisoformat(d['datetime']) < today:
                continue

            e = event.copy()
            e['location'] = location
            e['date'] = d['formatted']
            e['time'] = d.get('time', '')
            e['start_datetime'] = self.parse_time_to_datetime(d.get('datetime'), e['time'])
            e.pop('dates', None)

            # ✅ Map coordinates based on location
            coords = VENUE_COORDINATES.get(location)
            if coords:
                e['latitude'] = coords['latitude']
                e['longitude'] = coords['longitude']

            expanded.append(e)

        return expanded or [event]

    def scrape_all_events(self, expand_dates=True, filter_family=True, filter_past=True) -> List[Dict]:
        urls = self.get_event_urls()
        all_events = []
        for url in urls:
            event = self.scrape_event_details(url)
            if 'error' in event:
                continue
            if filter_family and not self.is_family_event(event['title']):
                continue
            if expand_dates:
                all_events.extend(self.expand_event_dates(event, filter_past))
            else:
                all_events.append(event)
            time.sleep(self.delay)
        return all_events

    def save_to_json(self, events, filename='newcastle_events.json'):
        columns = ['title', 'date', 'start_datetime', 'time', 'location', 'latitude', 'longitude', 'url']
        clean = [{k: e.get(k) for k in columns} for e in events]
        with open(filename, 'w', encoding='utf-8') as f:
            json.dump(clean, f, indent=2, ensure_ascii=False)
        print(f"Saved {len(clean)} events → {filename}")

    def upload_to_supabase(self, events, supabase_url, supabase_key, table='events_newcastle'):
        supabase: Client = create_client(supabase_url, supabase_key)
        columns = ['title', 'date', 'start_datetime', 'time', 'location', 'latitude', 'longitude', 'url']
        clean = [{k: e.get(k) for k in columns} for e in events if 'error' not in e]
        require_min_records(clean, MIN_EVENTS, "Newcastle events")
        supabase.table(table).delete().neq('title', '').execute()
        supabase.table(table).insert(clean).execute()
        print(f"Uploaded {len(clean)} records to {table}")

def main():
    scraper = NewcastleEventsScraper(delay=1)
    try:
        events = scraper.scrape_all_events()
    finally:
        scraper.close()
    scraper.save_to_json(events)

    supabase_url = os.environ.get('SUPABASE_URL')
    supabase_key = os.environ.get('SUPABASE_KEY')
    if supabase_url and supabase_key:
        scraper.upload_to_supabase(events, supabase_url, supabase_key)
    else:
        require_supabase_credentials()

if __name__ == "__main__":
    main()
