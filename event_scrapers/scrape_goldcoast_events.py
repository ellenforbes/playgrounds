"""
City of Gold Coast kids' events -> Supabase `events_goldcoast`.

Sources (both on the council website, using the same calendar system):
  - Libraries:        https://www.goldcoast.qld.gov.au/libraries/Whats-on
  - Active & Healthy: https://www.goldcoast.qld.gov.au/Things-to-do/Active-Healthy-program/Active-Healthy-calendar

The listings are filtered by the site's own categories (see SOURCES), so no title keywords
are needed. Each event page then gives every session date plus the venue coordinates.

Some of these events are also on Eventbrite. main_eventbrite.py leaves out any that are in
this table, so it should run after this scraper.

Usage:
  python scrape_goldcoast_events.py            # scrape and upload to Supabase
  python scrape_goldcoast_events.py --dry-run  # scrape only, write a CSV preview
"""

import csv
import re
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from urllib.parse import quote, urljoin

import requests
from bs4 import BeautifulSoup

from scraper_guard import require_min_records, require_supabase_credentials

SITE = "https://www.goldcoast.qld.gov.au"
# Mostly general adult classes, some of them also under "Parents". Unless the site lists a
# class for kids, it's only kept if its title matches FAMILY_YOGA.
YOGA_CATEGORY = "Yoga and Pilates"
KIDS_CATEGORY = "Kids and school holidays"
FAMILY_YOGA = re.compile(r"\b(kids?|child(ren)?|famil(y|ies)|teens?|bub|bubs|baby|babies|mums?|parents?)\b", re.I)

# "listing" is the calendar's internal name, which the site needs in its filter URLs.
SOURCES = [
    {
        "url": f"{SITE}/libraries/Whats-on",
        "listing": "GC CL Library Events Listing Full Width Grid",
        "categories": ["Babies & toddlers", "Kids & families"],
    },
    {
        "url": f"{SITE}/Things-to-do/Active-Healthy-program/Active-Healthy-calendar",
        "listing": "GC CL Public Active and Healthy Activities",
        "categories": [KIDS_CATEGORY, "Parents", YOGA_CATEGORY],
    },
]
TABLE = "events_goldcoast"

MIN_EVENTS = 20  # fail the Action (and leave the table alone) if fewer sessions are scraped
DAYS_AHEAD = 60  # weekly programs list a year of dates; the map only shows the next 28 days
WORKERS = 3      # pages fetched at once; the site slows down if this is higher

BRISBANE = timezone(timedelta(hours=10))  # Queensland has no daylight saving
HEADERS = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                  "(KHTML, like Gecko) Chrome/130.0 Safari/537.36"
}


def fetch(url, attempts=3):
    for attempt in range(1, attempts + 1):
        try:
            resp = requests.get(url, headers=HEADERS, timeout=30)
            resp.raise_for_status()
            return BeautifulSoup(resp.text, "html.parser")
        except requests.RequestException as e:
            if attempt == attempts:
                raise
            print(f"⚠ Retrying {url}: {e}")


def text_of(element):
    """Element text with whitespace (including &nbsp;) collapsed, or None."""
    if element is None:
        return None
    return re.sub(r"\s+", " ", element.get_text(" ")).strip() or None


def listing_url(source, category, page):
    url = (f"{source['url']}?dlv_{quote(source['listing'])}"
           f"=(dd_OC%20Event%20Categories={quote(category)})")
    return url + (f"(pageindex={page})" if page > 1 else "")


def parse_listing(soup):
    events = []
    for article in soup.select("div.list-item-container article"):
        link = article.find("a", href=True)
        title = text_of(article.select_one(".list-item-title"))
        if not (link and title):
            continue
        address = text_of(article.select_one(".list-item-address"))
        events.append({
            "title": re.sub(r"^A&H\s+", "", title),  # Active & Healthy prefix
            "url": urljoin(SITE, link["href"]),
            "description": text_of(article.select_one(".list-item-block-desc")),
            # "Nerang Library, Price Street, Nerang 4211" -> "Nerang Library"
            "location": address.split(",")[0].strip() if address else None,
        })
    return events


def get_category_events(source, category, pool):
    first = fetch(listing_url(source, category, 1))
    info = re.search(r"Page \d+ of (\d+)", text_of(first.select_one(".seamless-pagination-info")) or "")
    pages = int(info.group(1)) if info else 1
    urls = [listing_url(source, category, page) for page in range(2, pages + 1)]
    events = [event for soup in [first, *pool.map(fetch, urls)] for event in parse_listing(soup)]
    print(f"{category}: {len(events)} events on {pages} page(s)")
    return events


def is_general_yoga(event, categories):
    return (YOGA_CATEGORY in categories and KIDS_CATEGORY not in categories
            and not FAMILY_YOGA.search(event["title"]))


def get_sessions(event, now):
    """Return one row per upcoming session on the event's page."""
    soup = fetch(event["url"])

    latitude = longitude = None
    coords = re.match(r"(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)", text_of(soup.select_one(".gmap-latlong")) or "")
    if coords:
        latitude, longitude = float(coords.group(1)), float(coords.group(2))

    rows = {}
    for item in soup.select("li.multi-date-item"):
        start = datetime(*(int(item[f"data-start-{part}"]) for part in ("year", "month", "day", "hour", "mins")),
                         tzinfo=BRISBANE)
        if now <= start <= now + timedelta(days=DAYS_AHEAD):
            rows[start] = {
                **event,
                "datetime": start.isoformat(),
                "latitude": latitude,
                "longitude": longitude,
                "display_category": "council",
            }
    return list(rows.values())


def scrape():
    events = {}  # keyed by URL: an event can be in several categories
    categories = {}
    now = datetime.now(BRISBANE)
    with ThreadPoolExecutor(WORKERS) as pool:
        for source in SOURCES:
            for category in source["categories"]:
                found = get_category_events(source, category, pool)
                if not found:
                    sys.exit(f"❌ No events listed under '{category}'. Not updating Supabase - "
                             f"the source website may have changed.")
                for event in found:
                    events.setdefault(event["url"], event)
                    categories.setdefault(event["url"], set()).add(category)

        total = len(events)
        events = {url: event for url, event in events.items()
                  if not is_general_yoga(event, categories[url])}
        print(f"Left out {total - len(events)} general yoga and Pilates classes")
        print(f"{len(events)} unique events")
        results = list(pool.map(lambda event: get_sessions(event, now), events.values()))

    rows = []
    for event, sessions in zip(events.values(), results):
        if not sessions:
            print(f"  - no sessions in the next {DAYS_AHEAD} days: {event['title']}")
        elif sessions[0]["latitude"] is None:
            print(f"  ⚠ no coordinates, won't show on the map: {event['title']}")
        rows.extend(sessions)
    return sorted(rows, key=lambda r: (r["datetime"], r["title"]))


def upload(rows):
    from supabase import create_client

    supabase = create_client(*require_supabase_credentials())
    supabase.table(TABLE).delete().neq("title", "").execute()
    supabase.table(TABLE).insert(rows).execute()
    print(f"Uploaded {len(rows)} records to {TABLE}")


def write_preview(rows, path="goldcoast_events_preview.csv"):
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(f"Wrote preview to {path}")


def main():
    rows = scrape()
    require_min_records(rows, MIN_EVENTS, "Gold Coast events")
    if "--dry-run" in sys.argv:
        write_preview(rows)
    else:
        upload(rows)


if __name__ == "__main__":
    main()
