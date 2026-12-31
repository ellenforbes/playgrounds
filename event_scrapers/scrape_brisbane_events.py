"""
Brisbane City Council kid-friendly events -> Supabase `brisbane_events`.

Source: Brisbane City Council open data (Opendatasoft Explore API v2.1)
  - brisbane-city-council-events   (rolling window, capped at ~2000 events / ~5 weeks)
  - library-events                 (runs months ahead; ~40% not in the main dataset)
  - brisbane-city-council-events-locations (venue coordinates, used as a fallback)

Both event datasets share the same fields and the same `web_link` per event,
so they are merged and de-duplicated on `web_link`.

Usage:
  python scrape_brisbane_events.py            # fetch, filter, upsert to Supabase
  python scrape_brisbane_events.py --dry-run  # fetch and filter only, write CSV summary
"""

import csv
import os
import re
import sys
from datetime import datetime, timezone

import requests

API = "https://data.brisbane.qld.gov.au/api/explore/v2.1/catalog/datasets"
EVENT_DATASETS = ["brisbane-city-council-events", "library-events"]
LOCATIONS_DATASET = "brisbane-city-council-events-locations"
TABLE = "brisbane_events"

# Abort before touching the table if we get fewer kid events than this:
# protects against wiping the table when the API returns a partial/empty export.
MIN_EXPECTED_EVENTS = 200

# "Teens" is deliberately excluded: on its own it mostly tags adult fitness classes and
# walks that also list "Young adults, Adults". Teen events suitable for kids still
# match through `age` text such as "Suitable for ages 8+".
KID_AGE_RANGES = {"Kids", "Preschool kids", "Infants and toddlers"}
KID_EVENT_TYPES = {"Family events", "School holidays"}
KID_LIBRARY_TYPES = {
    "Children's literacy", "Children's storytime", "Toddler time",
    "Babies", "books & rhymes", "Babies, books & rhymes",
    "Technology for kids", "School holidays",
}
ADULT_ONLY_PATTERNS = re.compile(r"not recommended for children|pregnan", re.I)
# Matched in the event's name. parkrun lets children join in, but it's a weekly 5 km run rather than a kids' event.
EXCLUDED_NAMES = re.compile(r"\bpark\s?run\b", re.I)
ALL_AGES_PATTERN = re.compile(r"\ball ages\b", re.I)
# First number in an age description, e.g. "0-1 year olds", "Suitable for ages 8+",
# "4 years and over", "10 - 17 years", "Suitable for ages 1.5-5 years".
FIRST_AGE_NUMBER = re.compile(r"(\d+(?:\.\d+)?)")
MAX_CHILD_START_AGE = 12


def fetch_export(dataset):
    """Fetch a whole dataset via the export endpoint (no 10k pagination limit)."""
    resp = requests.get(f"{API}/{dataset}/exports/json", timeout=120)
    resp.raise_for_status()
    return resp.json()


def as_list(value):
    """Opendatasoft multi-value fields come back as lists; tolerate strings/None."""
    if value is None:
        return []
    if isinstance(value, list):
        return [str(v).strip() for v in value if v is not None and str(v).strip()]
    return [v.strip() for v in str(value).split(",") if v.strip()]


def as_text(value):
    """Flatten lists for text columns."""
    if value is None:
        return None
    if isinstance(value, list):
        return ", ".join(str(v) for v in value) or None
    return str(value)


def age_text_is_kid_friendly(age):
    if not age:
        return False
    if ADULT_ONLY_PATTERNS.search(age):
        return False
    if ALL_AGES_PATTERN.search(age):
        return True
    match = FIRST_AGE_NUMBER.search(age)
    return bool(match) and float(match.group(1)) <= MAX_CHILD_START_AGE


def kid_friendly_reason(event):
    """Return why an event counts as kid-friendly, or None if it doesn't."""
    if KID_AGE_RANGES & set(as_list(event.get("agerange"))):
        return "agerange"
    if KID_EVENT_TYPES & set(as_list(event.get("event_type"))):
        return "event_type"
    if KID_LIBRARY_TYPES & set(as_list(event.get("libraryeventtypes"))):
        return "libraryeventtypes"
    if age_text_is_kid_friendly(event.get("age")):
        return "age_text"
    return None


def normalise(name):
    return re.sub(r"\s+", " ", (name or "")).strip().lower()


def build_location_lookup():
    lookup = {}
    for loc in fetch_export(LOCATIONS_DATASET):
        lat, lon = loc.get("latitude"), loc.get("longitude")
        if lat is None or lon is None:
            continue
        for key in (loc.get("venue_name"), loc.get("venue_address")):
            if key:
                lookup.setdefault(normalise(key), (lat, lon, loc.get("suburb")))
    return lookup


def coordinates(event, location_lookup):
    geo = event.get("geolocation") or {}
    if geo.get("lat") is not None and geo.get("lon") is not None:
        return geo["lat"], geo["lon"], None
    for key in (event.get("location"), event.get("venue"), event.get("venueaddress")):
        hit = location_lookup.get(normalise(key))
        if hit:
            return hit
    return None, None, None


def to_row(event, location_lookup):
    lat, lon, fallback_suburb = coordinates(event, location_lookup)
    return {
        "subject": as_text(event.get("subject")),
        "web_link": event.get("web_link"),
        "location": as_text(event.get("location")),
        "start_datetime": event.get("start_datetime"),
        "end_datetime": event.get("end_datetime"),
        "formatteddatetime": as_text(event.get("formatteddatetime")),
        "description": as_text(event.get("description")),
        "event_type": as_list(event.get("event_type")),
        "cost": as_text(event.get("cost")),
        "bookings": as_text(event.get("bookings")),
        "bookingsrequired": as_text(event.get("bookingsrequired")),
        "parentevent": as_text(event.get("parentevent")),
        "agerange": as_list(event.get("agerange")),
        "activitytype": as_text(event.get("activitytype")),
        "status": as_text(event.get("status")),
        "venue_address": as_text(event.get("venueaddress")),
        "latitude": lat,
        "longitude": lon,
        "suburb": as_text(event.get("suburb")) or fallback_suburb,
        "display_category": "council",
    }


def collect_events():
    now = datetime.now(timezone.utc).isoformat()
    merged = {}
    for dataset in EVENT_DATASETS:
        records = fetch_export(dataset)
        print(f"Fetched {len(records)} events from {dataset}")
        for event in records:
            link = event.get("web_link")
            if link:
                merged.setdefault(link, event)
    print(f"{len(merged)} unique events across datasets")

    location_lookup = build_location_lookup()
    rows, reasons = [], {}
    skipped = {"excluded": 0, "not_kid_friendly": 0, "cancelled": 0, "finished": 0, "no_coordinates": 0}
    for event in merged.values():
        if EXCLUDED_NAMES.search(as_text(event.get("subject")) or ""):
            skipped["excluded"] += 1
            continue
        reason = kid_friendly_reason(event)
        if not reason:
            skipped["not_kid_friendly"] += 1
            continue
        if (event.get("status") or "").lower() == "cancelled":
            skipped["cancelled"] += 1
            continue
        if (event.get("end_datetime") or event.get("start_datetime") or "") < now:
            skipped["finished"] += 1
            continue
        row = to_row(event, location_lookup)
        if row["latitude"] is None:
            skipped["no_coordinates"] += 1
            continue
        rows.append(row)
        reasons[reason] = reasons.get(reason, 0) + 1

    print(f"Kept {len(rows)} kid-friendly events; matched by: {reasons}")
    print(f"Skipped: {skipped}")
    return rows


def upload(rows, supabase_url, supabase_key):
    from supabase import create_client

    supabase = create_client(supabase_url, supabase_key)

    for i in range(0, len(rows), 500):
        supabase.table(TABLE).upsert(rows[i:i + 500], on_conflict="web_link").execute()
    print(f"Upserted {len(rows)} events")

    # Remove events no longer in the feeds (finished, cancelled or withdrawn).
    current = {r["web_link"] for r in rows}
    existing, page = [], 0
    while True:
        batch = (supabase.table(TABLE).select("web_link")
                 .range(page * 1000, page * 1000 + 999).execute().data)
        existing.extend(r["web_link"] for r in batch if r.get("web_link"))
        if len(batch) < 1000:
            break
        page += 1
    stale = [link for link in existing if link not in current]
    for i in range(0, len(stale), 100):
        supabase.table(TABLE).delete().in_("web_link", stale[i:i + 100]).execute()
    print(f"Removed {len(stale)} stale events")


def write_summary_csv(rows, path="brisbane_events_preview.csv"):
    fields = ["subject", "start_datetime", "location", "suburb", "agerange", "event_type", "status", "web_link"]
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, fieldnames=fields, extrasaction="ignore")
        writer.writeheader()
        for row in sorted(rows, key=lambda r: r["start_datetime"] or ""):
            writer.writerow({**row, "agerange": ", ".join(row["agerange"]), "event_type": ", ".join(row["event_type"])})
    print(f"Wrote preview to {path}")


def main():
    rows = collect_events()
    if len(rows) < MIN_EXPECTED_EVENTS:
        sys.exit(f"Only {len(rows)} events found (expected >= {MIN_EXPECTED_EVENTS}); not updating Supabase.")

    if "--dry-run" in sys.argv:
        write_summary_csv(rows)
        return

    supabase_url = os.environ.get("SUPABASE_URL")
    supabase_key = os.environ.get("SUPABASE_KEY")
    if not (supabase_url and supabase_key):
        sys.exit("SUPABASE_URL and SUPABASE_KEY must be set (or use --dry-run).")
    upload(rows, supabase_url, supabase_key)


if __name__ == "__main__":
    main()
