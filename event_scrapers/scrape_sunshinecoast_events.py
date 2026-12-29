"""
Sunshine Coast kids' events -> Supabase `events_sunshinecoast`.

Source: Sunshine Coast Council's events site, https://events.sunshinecoast.qld.gov.au, which
has library sessions, council events and community events. Its sitemap lists every upcoming
date in date order, and each event page has the time, venue and coordinates.

To keep requests down, one page is read per event title to decide if it's for kids, then the
other dates are only read for the ones that are.

Weekly Storytime and Rhymetime aren't on this site: the libraries only publish a timetable.

The site sends GitHub's servers blank event pages, so this runs weekly on Ellen's computer
(see run_local_scraper.ps1). DAYS_AHEAD leaves a week spare for that.

Usage:
  python scrape_sunshinecoast_events.py            # scrape and upload to Supabase
  python scrape_sunshinecoast_events.py --dry-run  # scrape only, write a CSV preview
"""

import csv
import html
import json
import re
import sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

import requests

from scraper_guard import require_min_records, require_supabase_credentials

SITE = "https://events.sunshinecoast.qld.gov.au"
TABLE = "events_sunshinecoast"

MIN_EVENTS = 5   # fail the Action (and leave the table alone) if fewer sessions are found
DAYS_AHEAD = 35  # the map shows the next 28 days
WORKERS = 3      # pages fetched at once

BRISBANE = timezone(timedelta(hours=10))  # Queensland has no daylight saving

KIDS_TITLE = re.compile(r"\b(famil(y|ies)|teens?|story ?time|rhyme ?time)\b", re.I)
# "family", "teens" and "all ages" are too common in ads for concerts and markets to use here
KIDS_TEXT = re.compile(
    r"\b(kids|child(ren)?|toddlers?|bab(y|ies)|families|school holidays?|lego|"
    r"age[sd]? (\d|1[0-5]))\b", re.I)
NOT_KIDS = re.compile(
    r"\b(18\+|over 18s?|adults only|grief|shopping tour|tribute|comedy|criminals|"
    # Already on the map: the council's Eventbrite page has this one (see eventbrite_common.py)
    r"turtlecare)", re.I)

# The site takes listings from anyone; the rest are shown on the map as "other"
COUNCIL_RUN = re.compile(r"\b(librar(y|ies)|council|botanic gardens?)\b", re.I)

# The site gives only the street address for some libraries
LIBRARIES = [
    (r"Omrah Ave(nue)?, Caloundra", "Caloundra Library"),
    (r"Currie and Bury", "Nambour Library"),
    (r"4A Elizabeth St", "Kenilworth Library"),
    (r"5 Coral St", "Maleny Library"),
    (r"6 Park St", "Coolum Library"),
    (r"25 Peachester R", "Beerwah Library"),
    (r"44 Sixth Ave", "Maroochydore Library"),
    (r"30 Nanyima St", "Kawana Library"),
]


def fetch(url, attempts=3):
    for attempt in range(1, attempts + 1):
        try:
            resp = requests.get(url, headers={"User-Agent": "kids-events-map/1.0"}, timeout=40)
            resp.raise_for_status()
            return resp.text
        except requests.RequestException as e:
            if attempt == attempts:
                raise
            print(f"⚠ Retrying {url}: {e}")


def get_event_urls(pool):
    """Every upcoming event page, soonest first. There is one page per date."""
    sitemaps = [u for u in re.findall(r"<loc>([^<]+)", fetch(f"{SITE}/sitemap.xml")) if "/event-sitemap/" in u]
    return [url for page in pool.map(fetch, sitemaps) for url in re.findall(r"<loc>([^<]+)", page)]


def check_pages_readable(url):
    """Stop if an event page has no event details, e.g. because the site has shown a bot check instead."""
    page = fetch(url)
    if "application/ld+json" not in page:
        title = re.search(r"<title[^>]*>(.*?)</title>", page, re.S)
        text = re.sub(r"\s+", " ", re.sub(r"<(script|style).*?</\1>|<[^>]+>", " ", page, flags=re.S)).strip()
        sys.exit(f"❌ No event details on {url}\n   Not updating Supabase. The site sent {len(page)} characters, "
                 f"titled {title.group(1).strip() if title else None!r}: {text[:300]!r}")


def get_event(url):
    """Return the event on a page, or None if the page has gone or can't be read."""
    try:
        page = fetch(url)
        data = json.loads(re.search(r'<script type="application/ld\+json">(.*?)</script>', page, re.S).group(1))
        start = datetime.fromisoformat(data["startDate"]).replace(tzinfo=BRISBANE)
    except (requests.RequestException, AttributeError, KeyError, ValueError) as e:
        print(f"⚠ Skipped {url}: {e}")
        return None

    def script_value(name):
        match = re.search(rf'var {name} = "([^"]*)"', page)
        return float(match.group(1)) if match and match.group(1) else None

    address = html.unescape(data["location"]["name"])
    venue = re.search(r'fa-location-dot"></i><span>([^<]+)', page)
    location = html.unescape(venue.group(1)).strip() if venue else address
    location = next((name for pattern, name in LIBRARIES if re.search(pattern, address, re.I)), location)
    return {
        "title": html.unescape(data["name"]).strip(),
        "url": url,
        "description": re.sub(r"\s+", " ", html.unescape(data.get("description") or "")).strip() or None,
        "location": location,
        "start": start,
        "has_time": "T" in data["startDate"],
        "latitude": script_value("eventLocationX"),  # the site has X and Y this way round
        "longitude": script_value("eventLocationY"),
    }


def count_within(urls, end):
    """How many of the date-ordered pages start before `end`, by binary search."""
    low, high = 0, len(urls)
    while low < high:
        middle = (low + high) // 2
        event = next(filter(None, map(get_event, urls[middle:middle + 3])), None)
        if event is None or event["start"] < end:
            low = middle + 1
        else:
            high = middle
    return low


def is_kids_event(event):
    text = f"{event['title']} {event['description'] or ''}"
    return not NOT_KIDS.search(text) and bool(KIDS_TITLE.search(event["title"]) or KIDS_TEXT.search(text))


def scrape():
    now = datetime.now(BRISBANE)
    end = now + timedelta(days=DAYS_AHEAD)
    with ThreadPoolExecutor(WORKERS) as pool:
        urls = get_event_urls(pool)
        print(f"{len(urls)} dates on the events site")
        check_pages_readable(urls[0])
        by_title = {}  # the last part of the URL is the title
        for url in urls[:count_within(urls, end)]:
            by_title.setdefault(url.rsplit("/", 1)[-1], []).append(url)

        firsts = list(pool.map(get_event, [pages[0] for pages in by_title.values()]))
        kids = [(event, pages) for event, pages in zip(firsts, by_title.values()) if event and is_kids_event(event)]
        print(f"{len(by_title)} different events in the next {DAYS_AHEAD} days, {len(kids)} for kids")
        others = list(pool.map(get_event, [url for _, pages in kids for url in pages[1:]]))

    rows, skipped = [], Counter()
    for event in [event for event, _ in kids] + [event for event in others if event]:
        start, has_time = event.pop("start"), event.pop("has_time")
        if not has_time or not event["latitude"]:
            skipped[event["title"]] += 1
        elif now <= start <= end:
            is_council = COUNCIL_RUN.search(f"{event['title']} {event['location']} {event['description']}")
            rows.append({**event, "datetime": start.isoformat(),
                         "display_category": "council" if is_council else "other"})

    for (title, location), count in Counter((r["title"], r["location"]) for r in rows).items():
        print(f"  {count} x {title} ({location})")
    for title, count in skipped.items():
        print(f"  ⚠ left out, no start time or coordinates: {count} x {title}")
    return sorted(rows, key=lambda r: (r["datetime"], r["title"]))


def upload(rows):
    from supabase import create_client

    supabase = create_client(*require_supabase_credentials())
    supabase.table(TABLE).delete().neq("title", "").execute()
    supabase.table(TABLE).insert(rows).execute()
    print(f"Uploaded {len(rows)} records to {TABLE}")


def main():
    rows = scrape()
    require_min_records(rows, MIN_EVENTS, "Sunshine Coast events")
    if "--dry-run" in sys.argv:
        with open(f"{TABLE}_preview.csv", "w", newline="", encoding="utf-8-sig") as f:
            writer = csv.DictWriter(f, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)
        print(f"Wrote preview to {TABLE}_preview.csv")
    else:
        upload(rows)


if __name__ == "__main__":
    main()
