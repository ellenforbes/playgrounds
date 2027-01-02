"""
Gympie Library kids' events -> Supabase `events_gympie`.

Source: the library's public RSS feed. See mylibrary_feed.py for how it works and why only
events that name their venue can be used. Few name their branch so far (Jan 2027), but more
will be picked up if the library adds it.

Usage:
  python scrape_gympie_events.py            # fetch and upload to Supabase
  python scrape_gympie_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import run

# Name shown on the map: (pattern to look for, latitude, longitude). From the State Library's list.
VENUES = {
    "Goomeri Library": (r"Goomeri Library", -26.181678, 152.067429),
    "Gympie Library": (r"Gympie Library", -26.189647, 152.665471),
    "Imbil Library": (r"Imbil Library", -26.459252, 152.677301),
    "Kilkivan Library": (r"Kilkivan Library", -26.086272, 152.239995),
    "Rainbow Beach Library": (r"Rainbow Beach Library", -25.905662, 153.090044),
    "Tin Can Bay Library": (r"Tin Can Bay Library", -25.914805, 153.005879),
}

if __name__ == "__main__":
    run(
        name="Gympie Library",
        feed_url="https://gympie.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_gympie",
        min_feed_events=50,
    )
