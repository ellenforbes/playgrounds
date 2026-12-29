"""
Scenic Rim Libraries kids' events -> Supabase `events_scenicrim`.

Source: the library's public RSS feed. See mylibrary_feed.py for how it works and why only
events that name their venue can be used.

Usage:
  python scrape_scenicrim_events.py            # fetch and upload to Supabase
  python scrape_scenicrim_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import run

# Name shown on the map: (pattern to look for, latitude, longitude). From OpenStreetMap.
VENUES = {
    # Jubilee Park is next to the library and used for its outdoor sessions
    "Beaudesert Library": (r"Beaudesert Library|Jubilee Park", -27.9898971, 152.9956875),
    "Boonah Library": (r"Boonah Library", -27.9984718, 152.6819412),
    "Canungra Library": (r"Canungra Library", -28.0180873, 153.1643237),
    "Tamborine Mountain Library": (r"Tamborine Mountain Library", -27.9244266, 153.1850124),
}

if __name__ == "__main__":
    run(
        name="Scenic Rim Libraries",
        feed_url="https://scenicrim.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_scenicrim",
        min_feed_events=15,
    )
