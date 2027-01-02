"""
Kids' events at big stores -> Supabase `events_stores` ("Store Events" on the map).

Sources, all public and read the same way the store's own web page reads them:
  - Bunnings: the "Find & book a workshop" list, https://bookings.bunnings.com.au/events/au
              (Queensland, and NSW north of Sydney)
  - IKEA:     the store events list, https://www.ikea.com/au/en/stores/events/ (Logan, North Lakes)
  - Apple:    each store's Today at Apple calendar, "Kids & Families" sessions (about two weeks)

Spotlight and Westfield also run kids' events, but their websites have a bot check, so they are not scraped.

Bunnings refuses requests from GitHub's servers, so it runs on Ellen's computer (see run_local_scraper.ps1).
IKEA and Apple run on GitHub Actions.

Each store chain is replaced separately: if one can't be read, its old events stay, the others still
update, and the run ends with an error.

Bunnings events only name the store, so bunnings_stores.json has each store's position (from the
bunnings.com.au store pages). A new store is reported and skipped until it's added there.

Usage:
  python scrape_store_events.py                       # every chain: fetch and upload to Supabase
  python scrape_store_events.py IKEA Apple            # only these chains
  python scrape_store_events.py Bunnings --dry-run    # fetch only, write a CSV preview
"""

import json
import re
import sys
from collections import Counter
from datetime import datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

import requests

from mylibrary_feed import KIDS, clean, write_preview
from scraper_guard import require_min_records, require_supabase_credentials

TABLE = "events_stores"
HEADERS = {"User-Agent": "Mozilla/5.0"}
QLD = "Australia/Brisbane"
NSW = "Australia/Sydney"

BUNNINGS_API = "https://bookings.bunnings.com.au/events/webruntime/api/apex/execute"
BUNNINGS_EVENT = "https://bookings.bunnings.com.au/events/au/event-registration?c__eventKey="
BUNNINGS_STORES = json.loads((Path(__file__).parent / "bunnings_stores.json").read_text(encoding="utf-8"))
BUNNINGS_PAGE_SIZE = 200
# Charity stalls outside the store: open to everyone, but not a kids' event
FUNDRAISER = re.compile(r"sausage|cake stall|community engagement|fundrais", re.I)

IKEA_API = "https://customer.prod.store-events.ingka.com/api/v1.0/events"
IKEA_STORES = {  # name in the feed: (position from OpenStreetMap, events page)
    "IKEA Logan": ((-27.637894, 153.135265), "https://www.ikea.com/au/en/stores/events/ikea-logan/"),
    "IKEA North Lakes": ((-27.243523, 153.015708), "https://www.ikea.com/au/en/stores/events/ikea-north-lakes/"),
}

APPLE_STORES = {  # name in the web address: (latitude, longitude, time zone), from Apple's store pages
    "brisbane": (-27.46835, 153.027261, QLD),
    "carindale": (-27.50227, 153.10189, QLD),
    "chermside": (-27.3811, 153.032944, QLD),
    "robina": (-28.077575, 153.385213, QLD),
    "charlestown": (-32.96363, 151.69406, NSW),
}


def make_row(retailer, title, description, start, location, latitude, longitude, zone, url, cost, bookings):
    return {
        "retailer": retailer,
        "title": clean(title),
        "description": clean(description) or None,
        "datetime": start.astimezone(ZoneInfo(zone)).isoformat(),
        "start_timezone": zone,
        "location": location,
        "latitude": latitude,
        "longitude": longitude,
        "url": url,
        "cost": cost,
        "bookingsrequired": bookings,
        "display_category": "store",
    }


# ---------- Bunnings ----------

def fetch_bunnings(location):
    """Every upcoming event in a state. location is the page's own value for it, e.g. 'QLD;NQ'."""
    # The list's ID changes if Bunnings republishes the page's code, so read it from the page each time
    page = requests.get("https://bookings.bunnings.com.au/events/au", headers=HEADERS, timeout=60)
    page.raise_for_status()
    view = re.search(r"/events/webruntime/view/\w+/prod/en-US/aU_view", page.text)
    code = requests.get(f"https://bookings.bunnings.com.au{view.group(0)}", headers=HEADERS, timeout=60).text
    list_id = re.search(r'getApexInvoker\("","(@udd/\w+)","getEvents"', code).group(1)

    events, page_number, total = [], 1, None
    while total is None or len(events) < total:
        response = requests.get(BUNNINGS_API, headers=HEADERS, timeout=60, params={
            "language": "en-US", "asGuest": "true", "htmlEncode": "false", "namespace": "",
            "classname": list_id, "method": "getEvents", "isContinuation": "false", "cacheable": "true",
            "params": json.dumps({"request": {
                "country": "Australia", "location": location, "storeId": "", "demographic": "",
                "searchQuery": "", "pageNumber": page_number, "pageSize": BUNNINGS_PAGE_SIZE}}),
        })
        response.raise_for_status()
        result = response.json()["returnValue"]
        if not result["events"]:
            break
        events += result["events"]
        total = result["totalCount"]
        page_number += 1
    return events


def is_bunnings_kids_event(event):
    if event["demographic"] == "Children":
        return True
    return (event["demographic"] == "Adults and Children"
            and not FUNDRAISER.search(f"{event['title']} {event.get('description') or ''}"))


def scrape_bunnings():
    queensland = fetch_bunnings("QLD;NQ")
    require_min_records(queensland, 30, "Bunnings Queensland")
    rows, unknown = [], Counter()
    for event in queensland + fetch_bunnings("NSW"):
        if not is_bunnings_kids_event(event):
            continue
        store = BUNNINGS_STORES.get(event["venue"])
        if not store:
            if event["region"] == "QLD":  # NSW has many stores south of the map's area
                unknown[event["venue"]] += 1
            continue
        start = (datetime.fromisoformat(event["sessionDate"]).replace(tzinfo=ZoneInfo(store["timezone"]))
                 + timedelta(milliseconds=event["sessionStartTime"]))
        if event["isFull"]:
            bookings = "Fully booked"
        else:
            bookings = "Required" if event["registrationType"] == "Accepts Bookings" else None
        rows.append(make_row(
            "Bunnings", event["title"], event.get("description"), start, store["name"],
            store["latitude"], store["longitude"], store["timezone"],
            BUNNINGS_EVENT + event["publicEventKey"], "Free" if re.search(r"\bfree\b", event["title"], re.I) else None,
            bookings))
    for venue, count in unknown.items():
        print(f"  Not in bunnings_stores.json, so {count} event(s) skipped: {venue}")
    return rows


# ---------- IKEA ----------

def scrape_ikea():
    response = requests.get(IKEA_API, headers=HEADERS, timeout=60,
                            params={"countryCode": "au", "limit": 500, "status": "ACTIVE"})
    response.raise_for_status()
    events = response.json()
    # Counts every Australian store: having none at the Queensland stores can be normal
    require_min_records(events, 1, "IKEA Australia")
    rows = []
    for event in events:
        store = IKEA_STORES.get(event["location"]["store"]["storeName"])
        if not store:
            continue
        details = event["eventDetails"]["en"]
        text = f"{details['eventName']} {details['eventIntroduction']} {details['eventDescription']}"
        settings = event["registrationSettings"]
        if not (settings["childrenOnlyEvent"] or KIDS.search(text)):
            continue
        (latitude, longitude), url = store
        for slot in event["timeSlots"]:
            places = slot["registrationSettings"]["maxRegistrationCount"]
            full = places and slot["currentRegistrationCount"] >= places
            rows.append(make_row(
                "IKEA", details["eventName"], f"{details['eventIntroduction']} {details['eventDescription']}",
                datetime.fromtimestamp(slot["utcStartDate"], timezone.utc), event["location"]["store"]["storeName"],
                latitude, longitude, QLD, url,
                f"${event['price']['amount']:.2f}" if event["price"]["amount"] else "Free",
                "Fully booked" if full else "Required" if settings["registrationRequired"] else None))
    return rows


# ---------- Apple ----------

def read_apple_data(page_html):
    """The calendar's data is inside the page, in pieces that join into one long text."""
    pieces = re.findall(r'self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)', page_html)
    data = "".join(json.loads(piece) for piece in pieces)

    def value(key):
        position = data.index(f'"{key}":{{') + len(key) + 3
        return json.JSONDecoder().raw_decode(data, position)[0]

    kids = re.search(r'"name":"Kids & Families","collId":"kids-and-families","scheduleIds":(\[[^\]]*\])', data)
    return value("schedules"), value("courses"), json.loads(kids.group(1))


def scrape_apple():
    rows, sessions = [], 0
    for store, (latitude, longitude, zone) in APPLE_STORES.items():
        response = requests.get(f"https://www.apple.com/au/today/calendar/{store}/", headers=HEADERS, timeout=60)
        response.raise_for_status()
        response.encoding = "utf-8"
        schedules, courses, kids = read_apple_data(response.text)
        sessions += len(schedules)
        for session_id in kids:
            session = schedules[session_id]
            course = courses[session["courseId"]]
            rows.append(make_row(
                "Apple", course["name"], course["mediumDescription"],
                datetime.fromtimestamp(session["startTime"] / 1000, timezone.utc), session["storeTitle"],
                latitude, longitude, zone,
                f"https://www.apple.com/au/today/event/{course['urlTitle']}/{session_id}/?sn={session['storeNum']}",
                "Free", "Required"))
    require_min_records(range(sessions), 20, "Today at Apple (all sessions)")
    return rows


def upload(retailer, rows):
    from supabase import create_client

    supabase = create_client(*require_supabase_credentials())
    supabase.table(TABLE).delete().eq("retailer", retailer).execute()
    if rows:
        supabase.table(TABLE).insert(rows).execute()
    print(f"Uploaded {len(rows)} {retailer} events to {TABLE}")


SCRAPERS = {"Bunnings": scrape_bunnings, "IKEA": scrape_ikea, "Apple": scrape_apple}


def main():
    dry_run = "--dry-run" in sys.argv
    chosen = [arg for arg in sys.argv[1:] if not arg.startswith("--")] or list(SCRAPERS)
    unknown = [name for name in chosen if name not in SCRAPERS]
    if unknown:
        sys.exit(f"Unknown store: {', '.join(unknown)}. Choose from {', '.join(SCRAPERS)}.")
    preview, failed = [], []
    now = datetime.now(timezone.utc)
    for retailer in chosen:
        print(f"\n{retailer}")
        try:
            rows = [r for r in SCRAPERS[retailer]() if datetime.fromisoformat(r["datetime"]) >= now]
            rows.sort(key=lambda r: (r["datetime"], r["location"]))
            print(f"{len(rows)} upcoming kids' events at {len({r['location'] for r in rows})} stores")
            if dry_run:
                preview += rows
            else:
                upload(retailer, rows)
        except (Exception, SystemExit) as error:  # require_min_records exits; the other stores should still run
            print(f"❌ {retailer} not updated: {type(error).__name__}: {error}")
            failed.append(retailer)
    if dry_run:
        write_preview(preview, f"{TABLE}_preview.csv")
    if failed:
        sys.exit(f"❌ Not updated: {', '.join(failed)}")


if __name__ == "__main__":
    main()
