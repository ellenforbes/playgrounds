"""
Shared safety checks for the scrapers.

Scrapers used to print "No events to upload." and exit successfully when a source website
changed, so GitHub Actions showed green while the table went stale (or was emptied).
These helpers exit with an error instead, so the Action fails visibly and Supabase is
left untouched.
"""

import os
import sys


def require_min_records(records, minimum, source):
    """Exit with an error (before touching Supabase) if fewer than `minimum` records were scraped."""
    count = len(records or [])
    if count < minimum:
        sys.exit(
            f"❌ {source}: only {count} record(s) scraped (expected at least {minimum}). "
            f"Not updating Supabase - the source website may have changed."
        )
    print(f"✓ {source}: {count} record(s) scraped (minimum {minimum})")


def require_supabase_credentials():
    """Return (url, key), or exit with an error if either is missing."""
    url = os.environ.get("SUPABASE_URL")
    key = os.environ.get("SUPABASE_KEY")
    if not (url and key):
        sys.exit("❌ SUPABASE_URL and SUPABASE_KEY environment variables must be set.")
    return url, key
