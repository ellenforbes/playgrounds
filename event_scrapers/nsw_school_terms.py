"""
NSW (Eastern division) school term dates, shared by scrapers that expand
"every <weekday> during school term" programs into dated events.

Add the next year's terms here before the current list runs out.
"""

from datetime import datetime, timedelta

SCHOOL_TERM_DATES = {
    2025: {
        "terms": {
            "eastern_nsw": [
                ("Term 1", "2025-02-06", "2025-04-11"),
                ("Term 2", "2025-04-30", "2025-07-04"),
                ("Term 3", "2025-07-22", "2025-09-26"),
                ("Term 4", "2025-10-14", "2025-12-19"),
            ]
        }
    },
    2026: {
        "terms": {
            "eastern_nsw": [
                ("Term 1", "2026-01-27", "2026-04-02"),
                ("Term 2", "2026-04-20", "2026-07-03"),
                ("Term 3", "2026-07-20", "2026-09-25"),
                ("Term 4", "2026-10-12", "2026-12-17"),
            ]
        }
    },
    2027: {
        "terms": {
            "eastern_nsw": [
                ("Term 1", "2027-01-28", "2027-04-09"),
                ("Term 2", "2027-04-26", "2027-07-02"),
                ("Term 3", "2027-07-19", "2027-09-24"),
                ("Term 4", "2027-10-11", "2027-12-20"),
            ]
        }
    }
}


def weekly_term_dates(weekday, hour, minute, days_ahead=30, now=None):
    """
    Datetimes of a weekly program on `weekday` (0=Monday) at hour:minute that
    fall within NSW school terms, from now up to `days_ahead` days ahead.
    """
    now = now or datetime.now()
    cutoff = now + timedelta(days=days_ahead)
    dates = []
    for year in (now.year, now.year + 1):
        for _, start, end in SCHOOL_TERM_DATES.get(year, {}).get("terms", {}).get("eastern_nsw", []):
            day = datetime.strptime(start, '%Y-%m-%d')
            end_day = datetime.strptime(end, '%Y-%m-%d')
            day += timedelta(days=(weekday - day.weekday()) % 7)
            while day <= end_day:
                when = day.replace(hour=hour, minute=minute)
                if now < when <= cutoff:
                    dates.append(when)
                day += timedelta(weeks=1)
    return dates
