"""
Redland City Council kids' events -> Supabase `events_redland`.

Source: the public feed of the council's events calendar (libraries, art gallery, IndigiScapes
and community events), which is run on Trumba:
  https://www.trumba.com/calendars/redland-city-council.json
The council website itself blocks scripts, but it isn't needed: the feed has every session
with its venue, age ranges and event types.

Usage:
  python scrape_redland_events.py            # fetch and upload to Supabase
  python scrape_redland_events.py --dry-run  # fetch only, write a CSV preview
"""

import csv
import html
import re
import sys
import time
from collections import Counter
from datetime import datetime, timedelta, timezone
from urllib.parse import unquote_plus

import requests

from scraper_guard import require_min_records, require_supabase_credentials

FEED_URL = "https://www.trumba.com/calendars/redland-city-council.json"
TABLE = "events_redland"

MIN_EVENTS = 20    # fail the Action (and leave the table alone) if fewer sessions are found
DAYS_AHEAD = 60    # the map only shows the next 28 days
MAX_EVENTS = 1000  # the feed stops at 200 unless asked for more

BRISBANE = timezone(timedelta(hours=10))  # Queensland has no daylight saving

ADULT_AGES = re.compile(r"adults|seniors", re.I)
CHILD_AGES = re.compile(r"infants|preschool|kids|teens", re.I)
# Events for all ages are only kept if they're also aimed at families: by event type, or by title
FAMILY_TYPES = {"Family events", "School Holiday Activity"}
FAMILY_TITLE = re.compile(r"\b(kids?|child(ren)?|famil(y|ies)|bubs?|bab(y|ies)|toddlers?|mums?)\b", re.I)
# Exhibitions are tagged as family events but are just the gallery being open
NOT_FOR_KIDS = re.compile(r"\bexhibition\b", re.I)
CANCELLED = re.compile(r"\bcancell?ed\b", re.I)

# (pattern to look for in the event's location, name shown on the map, latitude, longitude).
# From OpenStreetMap. Other venues are looked up by address, see geocode().
VENUES = [
    (r"Cleveland Library", "Cleveland Library", -27.5253693, 153.2668246),
    (r"Capalaba Library", "Capalaba Library", -27.5238836, 153.1941162),
    (r"Victoria Point Library", "Victoria Point Library", -27.5855874, 153.2796284),
    (r"Point Lookout Library", "Point Lookout Library", -27.4259673, 153.5209113),
    (r"Dunwich Library", "Dunwich Library", -27.5015817, 153.4042728),
    # Before the art gallery, which also runs a space inside RPAC
    (r"RPAC|Redland Performing Arts Centre", "Redland Performing Arts Centre", -27.5252832, 153.2637176),
    (r"Redland Art Gallery", "Redland Art Gallery, Cleveland", -27.5260968, 153.2667844),
    (r"IndigiScapes", "IndigiScapes, Capalaba", -27.5487493, 153.2181000),
    (r"Thornlands Community Park", "Thornlands Community Park", -27.5700266, 153.2768034),
    (r"Wentworth Drive Park", "Wentworth Drive Park, Capalaba", -27.5391032, 153.1948498),
    (r"Raby Bay Harbour Park", "Raby Bay Harbour Park, Cleveland", -27.5240460, 153.2672097),
    (r"Club Pilates Thornlands", "Club Pilates Thornlands", -27.5672728, 153.2490453),
    (r"Wellington Point Bowls Club", "Wellington Point Bowls Club", -27.4921739, 153.2322952),
]

NOMINATIM_URL = "https://nominatim.openstreetmap.org/search"
NOMINATIM_HEADERS = {"User-Agent": "playground-event-scraper/1.0 (events map)"}
# Redland City including the islands: west, north, east, south
REDLAND_BOX = (153.13, -27.36, 153.56, -27.80)


def clean(text):
    """Plain text from the feed's HTML."""
    text = html.unescape(re.sub(r"<[^>]+>", " ", text or ""))
    return re.sub(r"\s+", " ", text).strip()


def fetch_events(now):
    params = {"startdate": now.strftime("%Y%m%d"), "days": DAYS_AHEAD, "events": MAX_EVENTS}
    resp = requests.get(FEED_URL, params=params, headers={"User-Agent": "Mozilla/5.0"}, timeout=60)
    resp.raise_for_status()
    events = resp.json()
    if len(events) >= MAX_EVENTS:
        print(f"⚠ The feed returned its maximum of {MAX_EVENTS} events, so later ones may be missing")
    return events


def custom_field(event, label):
    return next((f["value"] for f in event.get("customFields", []) if f["label"] == label), "") or ""


def is_kids_event(event):
    title, ages = clean(event["title"]), custom_field(event, "Age range")
    if NOT_FOR_KIDS.search(title) or not CHILD_AGES.search(ages):
        return False
    if not ADULT_AGES.search(ages):
        return True
    types = {t.strip() for t in custom_field(event, "Event Type").split(",")}
    return bool(types & FAMILY_TYPES or FAMILY_TITLE.search(title))


def geocode(address, cache):
    """Look up an address within Redland City. Returns (latitude, longitude) or (None, None)."""
    if address not in cache:
        cache[address] = (None, None)
        try:
            time.sleep(1.1)  # OpenStreetMap allows one request a second
            resp = requests.get(NOMINATIM_URL, headers=NOMINATIM_HEADERS, timeout=30, params={
                "q": address, "format": "json", "limit": 1, "countrycodes": "au",
                "viewbox": ",".join(map(str, REDLAND_BOX)), "bounded": 1})
            resp.raise_for_status()
            if resp.json():
                cache[address] = (float(resp.json()[0]["lat"]), float(resp.json()[0]["lon"]))
        except requests.RequestException as e:
            print(f"⚠ Could not look up {address}: {e}")
    return cache[address]


def get_venue(event, cache):
    """Return (name, latitude, longitude); the coordinates are None if it can't be found."""
    location = clean(event["location"])
    for pattern, name, lat, lon in VENUES:
        if re.search(pattern, location, re.I):
            return name, lat, lon
    # The location usually links to its full address on Google Maps
    link = re.search(r'maps\.google\.com/\?q=([^"&]+)', event["location"] or "")
    address = unquote_plus(link.group(1)) if link else location
    return (location, *(geocode(address, cache) if address else (None, None)))


def scrape():
    now = datetime.now(BRISBANE)
    events = fetch_events(now)
    print(f"{len(events)} events in the feed")

    rows, cache, no_venue = [], {}, Counter()
    for event in events:
        title = clean(event["title"])
        start = datetime.fromisoformat(event["startDateTime"]).replace(tzinfo=BRISBANE)
        if start < now or event.get("canceled") or CANCELLED.search(title) or not is_kids_event(event):
            continue
        name, lat, lon = get_venue(event, cache)
        if lat is None:
            no_venue[f"{title} ({name or 'no location'})"] += 1
            continue
        rows.append({
            "title": title,
            "url": event["permaLinkUrl"],
            "description": clean(event["description"]) or None,
            "location": name,
            "datetime": start.isoformat(),
            "latitude": lat,
            "longitude": lon,
            "display_category": "council",
        })

    print(f"{len(rows)} upcoming kids' sessions")
    for event, count in no_venue.items():
        print(f"  ⚠ left out, venue not found: {count} x {event}")
    return sorted(rows, key=lambda r: (r["datetime"], r["title"]))


def upload(rows):
    from supabase import create_client

    supabase = create_client(*require_supabase_credentials())
    supabase.table(TABLE).delete().neq("title", "").execute()
    supabase.table(TABLE).insert(rows).execute()
    print(f"Uploaded {len(rows)} records to {TABLE}")


def write_preview(rows, path="redland_events_preview.csv"):
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(f"Wrote preview to {path}")


def main():
    rows = scrape()
    require_min_records(rows, MIN_EVENTS, "Redland events")
    if "--dry-run" in sys.argv:
        write_preview(rows)
    else:
        upload(rows)


if __name__ == "__main__":
    main()
