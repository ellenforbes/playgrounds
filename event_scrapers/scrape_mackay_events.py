"""
Mackay Regional Council Libraries kids' events -> Supabase `events_mackay`.

Source: the library's public RSS feed. See mylibrary_feed.py for how it works and why only
events that name their venue can be used. Few name their branch so far (Jan 2027), but more
will be picked up if the library adds it.

Usage:
  python scrape_mackay_events.py            # fetch and upload to Supabase
  python scrape_mackay_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import run

# Name shown on the map: (pattern to look for, latitude, longitude). From the State Library's list.
VENUES = {
    "Dudley Denny City Library": (r"Dudley Denny( City)? Library", -21.140655, 149.185153),
    "Gordon White Library": (r"Gordon White Library", -21.117168, 149.160209),
    "Mirani Library": (r"Mirani Library", -21.15982, 148.862922),
    "Sarina Library": (r"Sarina Library", -21.421461, 149.216765),
    "Walkerston Library": (r"Walkerston Library", -21.160705, 149.065167),
}

if __name__ == "__main__":
    run(
        name="Mackay Regional Council Libraries",
        feed_url="https://mackay.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_mackay",
        min_feed_events=20,
    )
