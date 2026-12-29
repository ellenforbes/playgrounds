"""
Tweed library kids' events -> Supabase `events_tweed`.

Source: the public RSS feed of Richmond Tweed Regional Library (RTRL). See mylibrary_feed.py
for how it works. Unlike Logan and Scenic Rim, RTRL puts the branch in nearly every title
("Bop It Tots - Kingscliff"). The feed also covers Byron, Ballina and Lismore, but only the
Tweed Shire venues below are used.

Times are NSW local time (daylight saving), and the map shows them that way.

Usage:
  python scrape_tweed_events.py            # fetch and upload to Supabase
  python scrape_tweed_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import NSW, run

# Name shown on the map: (pattern to look for, latitude, longitude). From OpenStreetMap.
VENUES = {
    "Tweed Heads Library": (r"Tweed Heads", -28.1771838, 153.5421579),
    "Murwillumbah Library": (r"Murwillumbah", -28.3269461, 153.4013361),
    # Park sessions name the library too, as the wet weather venue
    "Kingscliff Library": (r"^(?!.*Faulks Park).*Kingscliff", -28.2595923, 153.5712713),
    "Faulks Park, Kingscliff": (r"Faulks Park", -28.2577315, 153.5820299),
    # Pottsville has no branch: sessions are just before the mobile library's stop here
    "Mobile Library, Philip Street, Pottsville": (r"Pottsville", -28.3918135, 153.5651039),
}

if __name__ == "__main__":
    run(
        name="Richmond Tweed Regional Library",
        feed_url="https://rtrl.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_tweed",
        min_feed_events=30,
        tz=NSW,
    )
