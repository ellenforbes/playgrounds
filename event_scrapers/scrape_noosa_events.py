"""
Noosa Libraries kids' events -> Supabase `events_noosa`.

Source: the library's public RSS feed, see mylibrary_feed.py for how it works. Noosa puts the
branch in its titles ("Storytime - Cooroy").

Usage:
  python scrape_noosa_events.py            # fetch and upload to Supabase
  python scrape_noosa_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import run

# Name shown on the map: (pattern to look for, latitude, longitude). From OpenStreetMap.
VENUES = {
    "Noosaville Library": (r"Noosaville", -26.4014228, 153.0492269),
    "Cooroy Library": (r"Cooroy", -26.4156756, 152.9106848),
}

if __name__ == "__main__":
    run(
        name="Noosa Libraries",
        feed_url="https://noosa.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_noosa",
        min_feed_events=10,
    )
