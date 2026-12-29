"""
Ipswich Art Gallery kids' events -> Supabase `events_ipswich`.

Source: the data behind https://www.ipswichartgallery.qld.gov.au/whats-on (council-run).

This is only a small part of what Ipswich has on. Ipswich Libraries' events are in its
catalogue (ipswich.spydus.com), whose robots.txt asks for no automated access, and the
council website blocks scripts, so neither is used.

Usage:
  python scrape_ipswich_events.py            # fetch and upload to Supabase
  python scrape_ipswich_events.py --dry-run  # fetch only, write a CSV preview
"""

import json
import re
import sys
from datetime import datetime, timedelta, timezone

import requests

from mylibrary_feed import clean, upload, write_preview
from scraper_guard import require_min_records

SITE = "https://www.ipswichartgallery.qld.gov.au"
TABLE = "events_ipswich"
LOCATION, LATITUDE, LONGITUDE = "Ipswich Art Gallery", -27.6147232, 152.7591228

BRISBANE = timezone(timedelta(hours=10))  # Queensland has no daylight saving
KIDS_TITLE = re.compile(r"\b(kids?|child(ren)?|famil(y|ies)|toddlers?|bab(y|ies)|teens?|school holidays?)\b", re.I)


def find_programs(data, found):
    """Collect every event and exhibition in the page's data, by ID."""
    if isinstance(data, dict):
        if data.get("type") in ("event", "exhibition") and data.get("startDate") and "content" in data:
            found[data["id"]] = data
        for value in data.values():
            find_programs(value, found)
    elif isinstance(data, list):
        for value in data:
            find_programs(value, found)
    return found


def get_sessions(event):
    """Repeating events list their dates in the text ("Friday, 29 January 2027")."""
    start = datetime.fromisoformat(event["startDate"]).astimezone(BRISBANE)
    end = datetime.fromisoformat(event.get("endDate") or event["startDate"]).astimezone(BRISBANE)
    sessions = set()
    for text in re.findall(r"\b\d{1,2} [A-Z][a-z]+ 20\d\d\b", clean(event["content"])):
        try:
            day = datetime.strptime(text, "%d %B %Y").date()
        except ValueError:
            continue
        if start.date() <= day <= end.date():
            sessions.add(datetime.combine(day, start.timetz()))
    return sorted(sessions or {start})


def scrape():
    resp = requests.get(f"{SITE}/whats-on", headers={"User-Agent": "Mozilla/5.0"}, timeout=60)
    resp.raise_for_status()
    data = re.search(r'<script id="__NEXT_DATA__"[^>]*>(.*?)</script>', resp.text, re.S)
    programs = find_programs(json.loads(data.group(1)), {}) if data else {}
    # Counts exhibitions too: there can be times with no kids' events coming up
    require_min_records(programs, 1, "Ipswich Art Gallery programs")

    now = datetime.now(BRISBANE)
    rows = []
    for event in programs.values():
        is_kids = (event.get("category") or {}).get("slug") == "kids" or KIDS_TITLE.search(event["title"])
        if event["type"] != "event" or not is_kids:
            continue
        for start in get_sessions(event):
            if start >= now:
                print(f"  {start:%a %d %b %Y %H:%M} {event['title']}")
                rows.append({
                    "title": clean(event["title"]),
                    "url": SITE + event["url"],
                    "description": clean(f"{event.get('description') or ''} {event.get('age') or ''} "
                                         f"{event.get('booking') or ''}") or None,
                    "location": LOCATION,
                    "datetime": start.isoformat(),
                    "latitude": LATITUDE,
                    "longitude": LONGITUDE,
                    "display_category": "council",
                })
    print(f"{len(rows)} upcoming kids' sessions")
    return sorted(rows, key=lambda r: r["datetime"])


if __name__ == "__main__":
    events = scrape()
    if "--dry-run" in sys.argv:
        write_preview(events, f"{TABLE}_preview.csv")
    else:
        upload(events, TABLE)
