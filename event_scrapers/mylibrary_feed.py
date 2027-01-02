"""
Shared code for council libraries that run their events on mylibrary.digital
(scrape_gladstone_events.py, scrape_gympie_events.py, scrape_logan_events.py,
scrape_mackay_events.py, scrape_moretonbay_events.py, scrape_noosa_events.py,
scrape_scenicrim_events.py, scrape_tweed_events.py). Each has a public RSS feed at
  https://<library>.events.mylibrary.digital/rss   (about a month of events)

The feed has no location field, so only events that name their venue somewhere in the text
can go on the map. Every part of a feed item is searched for the library's venue names, so
if a library starts including the branch (e.g. "Beenleigh Library") those events are picked
up without changes here. The event web pages do show the branch but are behind a bot check,
so they are not scraped.
"""

import csv
import html
import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import requests

from scraper_guard import require_min_records, require_supabase_credentials

BRISBANE = timezone(timedelta(hours=10))  # Queensland has no daylight saving
NSW = ZoneInfo("Australia/Sydney")

KIDS = re.compile(
    r"\b(kids?|child(ren)?|bab(y|ies)|toddlers?|famil(y|ies)|teens?|young people|youth|"
    r"story ?time|school holidays?|face painting|ages? (\d|1[0-7]))\b", re.I)
# Adult programs whose descriptions mention family or children
NOT_KIDS = re.compile(r"family history|be connected|child health clinic|^adult\b|\bfor adults\b", re.I)

# "Date/Time: Mon, 11 Jan 2027, 9:00am - 11:00am" (the end can be on another day)
DATE_TIME = re.compile(
    r"Date/Time:\s*\w+, (\d{1,2} \w{3} \d{4}), (\d{1,2}:\d{2}[ap]m)"
    r"(?:\s*-\s*(?:\w+, \d{1,2} \w{3} \d{4}, )?\d{1,2}:\d{2}[ap]m)?\s*")
# House rules that Scenic Rim adds to the end of every children's event
GUIDELINES = re.compile(r"\s*(Library Program Guidelines for|Please note the following Guidelines).*", re.I)


def clean(text):
    """Strip HTML and collapse whitespace."""
    text = html.unescape(re.sub(r"<[^>]+>", " ", text or ""))
    return re.sub(r"\s+", " ", text).strip()


def find_venue(text, venues):
    """Return the one venue named in the text, or None if there are none or several."""
    found = [name for name, (pattern, *_) in venues.items() if re.search(rf"\b(?:{pattern})\b", text, re.I)]
    return found[0] if len(found) == 1 else None


def fetch_items(feed_url):
    resp = requests.get(feed_url, headers={"User-Agent": "Mozilla/5.0"}, timeout=60)
    resp.raise_for_status()
    return ET.fromstring(resp.content).findall("./channel/item")


def parse_item(item, venues, tz=BRISBANE):
    """Return the event, or None if it has no readable date. Feed times are local, in tz."""
    description = clean(item.findtext("description"))
    match = DATE_TIME.search(description)
    if not match:
        return None
    start = datetime.strptime(f"{match.group(1)} {match.group(2)}", "%d %b %Y %I:%M%p")
    description = GUIDELINES.sub("", DATE_TIME.sub("", description, count=1))
    return {
        "title": clean(item.findtext("title")),
        "url": clean(item.findtext("link")),
        "description": description or None,
        "location": find_venue(clean(" ".join(item.itertext())), venues),
        "datetime": start.replace(tzinfo=tz).isoformat(),
    }


def is_kids_event(event):
    return (not NOT_KIDS.search(event["title"])
            and bool(KIDS.search(f"{event['title']} {event['description'] or ''}")))


def scrape(name, feed_url, venues, min_feed_events, tz=BRISBANE):
    # The minimum is for every dated event in the feed, not just the ones we can map: kids'
    # sessions with a named venue can stop in school holidays, so having none can be normal.
    items = fetch_items(feed_url)
    events = [event for event in (parse_item(item, venues, tz) for item in items) if event]
    require_min_records(events, min_feed_events, f"{name} feed")

    now = datetime.now(BRISBANE)
    kids = [e for e in events if is_kids_event(e) and datetime.fromisoformat(e["datetime"]) >= now]
    rows = []
    for event in kids:
        if event["location"]:
            _, latitude, longitude = venues[event["location"]]
            rows.append({**event, "latitude": latitude, "longitude": longitude, "display_category": "council"})

    print(f"{len(kids)} upcoming kids' sessions, {len(rows)} with a known venue")
    for (title, location), count in Counter((r["title"], r["location"]) for r in rows).most_common():
        print(f"  {count} x {title} ({location})")
    return sorted(rows, key=lambda r: (r["datetime"], r["title"]))


def upload(rows, table):
    from supabase import create_client

    supabase = create_client(*require_supabase_credentials())
    supabase.table(table).delete().neq("title", "").execute()
    if rows:
        supabase.table(table).insert(rows).execute()
    print(f"Uploaded {len(rows)} records to {table}")


def write_preview(rows, path):
    if not rows:
        print("Nothing to preview")
        return
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(f"Wrote preview to {path}")


def run(name, feed_url, venues, table, min_feed_events, tz=BRISBANE):
    """Scrape and upload, or with --dry-run just write a CSV preview."""
    rows = scrape(name, feed_url, venues, min_feed_events, tz)
    if "--dry-run" in sys.argv:
        write_preview(rows, f"{table}_preview.csv")
    else:
        upload(rows, table)
