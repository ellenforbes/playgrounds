"""
Removes Eventbrite events that the City of Gold Coast calendar already covers.

The council lists many of its Eventbrite events on its own website too.
scrape_goldcoast_events.py is the more complete source, so its copy is kept and the
Eventbrite one is left out (and deleted if an earlier run uploaded it).
"""

import re
from datetime import datetime, timedelta, timezone

from push_to_sb_cessnock import get_supabase_client

GOLDCOAST_TABLE = "events_goldcoast"
BRISBANE = timezone(timedelta(hours=10))
PAGE_SIZE = 1000


def title_and_start(title, start):
    """Match key for events whose council and Eventbrite pages have different IDs."""
    title = re.sub(r"^A&H\s+", "", (title or "").strip())
    return re.sub(r"\s+", " ", title).lower(), start


def get_goldcoast_keys(supabase):
    """Return the Eventbrite IDs and (title, local start) pairs in the Gold Coast table."""
    ids, sessions, offset = set(), set(), 0
    while True:
        rows = (supabase.table(GOLDCOAST_TABLE).select("title,url,datetime").order("id")
                .range(offset, offset + PAGE_SIZE - 1).execute().data)
        for row in rows:
            # Pages imported from Eventbrite have its event ID on the end of their URL
            match = re.search(r"-(\d{10,})$", row["url"] or "")
            if match:
                ids.add(match.group(1))
            start = datetime.fromisoformat(row["datetime"]).astimezone(BRISBANE)
            sessions.add(title_and_start(row["title"], start.strftime("%Y-%m-%dT%H:%M")))
        if len(rows) < PAGE_SIZE:
            return ids, sessions
        offset += PAGE_SIZE


def remove_goldcoast_duplicates(events, table_name):
    """Return the events not in the Gold Coast table, deleting old copies of the rest."""
    try:
        supabase = get_supabase_client()
        ids, sessions = get_goldcoast_keys(supabase)
        duplicates = {
            e["event_id"] for e in events
            if e["event_id"] in ids
            or title_and_start(e["name"], (e["start_date"] or "")[:16]) in sessions
        }
        if duplicates:
            supabase.table(table_name).delete().in_("event_id", sorted(duplicates)).execute()
    except Exception as e:
        # Every other region depends on this sync, so carry on with possible duplicates
        print(f"⚠ Could not check for Gold Coast duplicates: {e}")
        return events

    print(f"✓ Left out {len(duplicates)} event(s) already on the City of Gold Coast calendar")
    return [e for e in events if e["event_id"] not in duplicates]
