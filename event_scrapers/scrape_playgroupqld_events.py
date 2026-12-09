"""
Play Matters Australia (Playgroup QLD) playgroups -> Supabase `playgroups_qld`.

The playmatters.org.au search page was rebuilt in 2026 and now loads its results from
a paged JSON endpoint (/_hcms/api/playgroups). Reading that directly replaces the old
Selenium scraper: every record already has coordinates and the next session time.

Usage:
  python scrape_playgroupqld_events.py            # fetch and replace table contents
  python scrape_playgroupqld_events.py --dry-run  # fetch only, print a summary
"""

import os
import sys
from datetime import datetime, timedelta, timezone

import requests

API_URL = "https://playmatters.org.au/_hcms/api/playgroups"
DETAIL_URL = "https://playmatters.org.au/playgroups/{slug}"
TABLE = "playgroups_qld"
AEST = timezone(timedelta(hours=10))  # Queensland has no daylight saving
HEADERS = {"User-Agent": "Mozilla/5.0 (compatible; playground-finder-scraper)"}

# Fail loudly (red GitHub Action) instead of silently keeping stale data
# if the API changes or returns a partial result. There were 141 groups in Dec 2026.
MIN_EXPECTED_GROUPS = 30
MAX_PAGES = 100  # safety stop for the pagination loop


def fetch_all_playgroups():
    items, after = [], None
    for _ in range(MAX_PAGES):
        params = {"after": after} if after else None
        resp = requests.get(API_URL, params=params, headers=HEADERS, timeout=60)
        resp.raise_for_status()
        data = resp.json()
        items.extend(data.get("items") or [])
        if data.get("hasMore") and data.get("nextAfter"):
            after = data["nextAfter"]
        else:
            break
    print(f"Fetched {len(items)} playgroups from Play Matters API")
    return items


def to_aest_iso(utc_string):
    """'2026-12-10T23:30:00Z' -> '2026-12-11T09:30:00+10:00' (same format as before)."""
    if not utc_string:
        return None
    dt = datetime.fromisoformat(utc_string.replace("Z", "+00:00"))
    return dt.astimezone(AEST).isoformat()


def to_float(value):
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def format_location(pg):
    venue = (pg.get("pg_location_name") or "").strip()
    street = (pg.get("pg_address") or "").strip()
    suburb = (pg.get("pg_suburb") or pg.get("pg_city") or "").strip()
    postcode = (pg.get("pg_post_code") or "").strip()
    line2 = " ".join(p for p in [f"{suburb}," if suburb else "", "QLD", postcode] if p)
    return "\n".join(p for p in [venue, street, line2] if p)


def to_row(pg):
    return {
        "name": (pg.get("name") or "").strip(),
        "datetime_stamp": to_aest_iso(pg.get("pg_next_session_date_time")),
        "location": format_location(pg),
        "url": DETAIL_URL.format(slug=pg.get("slug") or pg.get("hs_object_id")),
        "description": (pg.get("pg_description") or "").strip(),
        "latitude": to_float(pg.get("pg_latitude")),
        "longitude": to_float(pg.get("pg_longitude")),
    }


def collect_rows():
    rows = []
    for pg in fetch_all_playgroups():
        state = (pg.get("pg_state") or {}).get("label")
        if state and state != "QLD":
            continue
        row = to_row(pg)
        if row["name"] and row["latitude"] is not None and row["longitude"] is not None:
            rows.append(row)
    print(f"Kept {len(rows)} QLD playgroups with a name and coordinates")
    return rows


def upload(rows, supabase_url, supabase_key):
    from supabase import create_client

    supabase = create_client(supabase_url, supabase_key)
    print(f"Clearing existing records from {TABLE}...")
    supabase.table(TABLE).delete().neq("name", "").execute()
    print(f"Inserting {len(rows)} records...")
    supabase.table(TABLE).insert(rows).execute()
    print(f"✅ Uploaded {len(rows)} records to {TABLE}")


def main():
    rows = collect_rows()
    if len(rows) < MIN_EXPECTED_GROUPS:
        sys.exit(f"❌ Only {len(rows)} playgroups found (expected >= {MIN_EXPECTED_GROUPS}); "
                 f"not updating Supabase. The Play Matters site may have changed.")

    if "--dry-run" in sys.argv:
        for row in sorted(rows, key=lambda r: r["datetime_stamp"] or "")[:5]:
            print(f"  {row['datetime_stamp']}  {row['name']}  ({row['location'].splitlines()[0]})  {row['url']}")
        return

    supabase_url = os.getenv("SUPABASE_URL")
    supabase_key = os.getenv("SUPABASE_KEY")
    if not (supabase_url and supabase_key):
        sys.exit("SUPABASE_URL and SUPABASE_KEY environment variables must be set (or use --dry-run).")
    upload(rows, supabase_url, supabase_key)


if __name__ == "__main__":
    main()
