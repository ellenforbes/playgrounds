"""
Logan Libraries kids' events -> Supabase `events_logan`.

Source: the library's public RSS feed (about a month of events)
  https://loganlibraries.events.mylibrary.digital/rss

The feed has no location field (Logan has been asked to add one, Dec 2026), so only events
that name their venue somewhere in the text can go on the map. Every part of a feed item is
searched for the names in VENUES, so if Logan starts including the branch name (e.g.
"Beenleigh Library") those events are picked up without changes here. The event web pages
do show the branch but are behind a bot check, so they are not scraped.

Usage:
  python scrape_logan_events.py            # fetch and upload to Supabase
  python scrape_logan_events.py --dry-run  # fetch only, write a CSV preview
"""

import csv
import html
import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter
from datetime import datetime, timedelta, timezone

import requests

from scraper_guard import require_min_records, require_supabase_credentials

FEED_URL = "https://loganlibraries.events.mylibrary.digital/rss"
TABLE = "events_logan"

# Checked against every dated event in the feed, not just the ones we can map: the park
# sessions stop in school holidays, so having none to upload can be normal.
MIN_FEED_EVENTS = 30

BRISBANE = timezone(timedelta(hours=10))  # Queensland has no daylight saving

# Name shown on the map: (pattern to look for, latitude, longitude). From OpenStreetMap.
VENUES = {
    "Beenleigh Library": (r"Beenleigh Library", -27.7181274, 153.2007950),
    "Greenbank Library": (r"Greenbank Library", -27.7304547, 152.9836017),
    "Jimboomba Library": (r"Jimboomba Library", -27.8295149, 153.0263608),
    "Logan Central Library": (r"Logan Central Library", -27.6427350, 153.1111272),
    "Logan Hyperdome Library": (r"Hyperdome Library", -27.6557590, 153.1713490),
    "Logan North Library": (r"Logan North Library", -27.6105850, 153.1189116),
    "Logan Village Library": (r"Logan Village Library", -27.7675406, 153.1051272),
    "Logan West Library": (r"Logan West Library", -27.6653669, 153.0427537),
    "Marsden Library": (r"Marsden Library", -27.6786693, 153.1175339),
    "Riverdale Park, Meadowbrook": (r"Riverdale Park", -27.6710354, 153.1587248),
    "Forestglen Park, Browns Plains": (r"Forestglen Park", -27.6611351, 153.0518263),
    "Underwood Park, Priestdale": (r"Funderwood Hollow|Underwood Park", -27.5989178, 153.1480577),
}

KIDS = re.compile(
    r"\b(kids?|child(ren)?|bab(y|ies)|toddlers?|famil(y|ies)|teens?|young people|youth|"
    r"story ?time|school holidays?)\b", re.I)
# Adult programs whose descriptions mention family or children
NOT_KIDS = re.compile(r"family history|be connected|^adult\b|\bfor adults\b", re.I)

DATE_TIME = re.compile(r"Date/Time:\s*\w+, (\d{1,2} \w{3} \d{4}), (\d{1,2}:\d{2}[ap]m)(?:\s*-\s*\d{1,2}:\d{2}[ap]m)?\s*")


def clean(text):
    """Strip HTML and collapse whitespace."""
    text = html.unescape(re.sub(r"<[^>]+>", " ", text or ""))
    return re.sub(r"\s+", " ", text).strip()


def find_venue(text):
    """Return the one venue named in the text, or None if there are none or several."""
    found = [name for name, (pattern, *_) in VENUES.items() if re.search(rf"\b(?:{pattern})\b", text, re.I)]
    return found[0] if len(found) == 1 else None


def fetch_items():
    resp = requests.get(FEED_URL, headers={"User-Agent": "Mozilla/5.0"}, timeout=60)
    resp.raise_for_status()
    return ET.fromstring(resp.content).findall("./channel/item")


def parse_item(item):
    """Return the event, or None if it has no readable date."""
    description = clean(item.findtext("description"))
    match = DATE_TIME.search(description)
    if not match:
        return None
    start = datetime.strptime(f"{match.group(1)} {match.group(2)}", "%d %b %Y %I:%M%p")
    return {
        "title": clean(item.findtext("title")),
        "url": clean(item.findtext("link")),
        "description": DATE_TIME.sub("", description, count=1) or None,
        "location": find_venue(clean(" ".join(item.itertext()))),
        "datetime": start.replace(tzinfo=BRISBANE).isoformat(),
    }


def is_kids_event(event):
    return (not NOT_KIDS.search(event["title"])
            and bool(KIDS.search(f"{event['title']} {event['description'] or ''}")))


def scrape():
    events = [event for event in map(parse_item, fetch_items()) if event]
    require_min_records(events, MIN_FEED_EVENTS, "Logan Libraries feed")

    now = datetime.now(BRISBANE)
    kids = [e for e in events if is_kids_event(e) and datetime.fromisoformat(e["datetime"]) >= now]
    rows = []
    for event in kids:
        if event["location"]:
            _, latitude, longitude = VENUES[event["location"]]
            rows.append({**event, "latitude": latitude, "longitude": longitude, "display_category": "council"})

    print(f"{len(kids)} upcoming kids' sessions, {len(rows)} with a known venue")
    for (title, location), count in Counter((r["title"], r["location"]) for r in rows).most_common():
        print(f"  {count} x {title} ({location})")
    return sorted(rows, key=lambda r: (r["datetime"], r["title"]))


def upload(rows):
    from supabase import create_client

    supabase = create_client(*require_supabase_credentials())
    supabase.table(TABLE).delete().neq("title", "").execute()
    if rows:
        supabase.table(TABLE).insert(rows).execute()
    print(f"Uploaded {len(rows)} records to {TABLE}")


def write_preview(rows, path="logan_events_preview.csv"):
    if not rows:
        print("Nothing to preview")
        return
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(f"Wrote preview to {path}")


def main():
    rows = scrape()
    if "--dry-run" in sys.argv:
        write_preview(rows)
    else:
        upload(rows)


if __name__ == "__main__":
    main()
