"""
Logan Libraries kids' events -> Supabase `events_logan`.

Source: the library's public RSS feed. See mylibrary_feed.py for how it works and why only
events that name their venue can be used. Logan has been asked to add
locations to the feed (Dec 2026).

Usage:
  python scrape_logan_events.py            # fetch and upload to Supabase
  python scrape_logan_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import run

# Name shown on the map: (pattern to look for, latitude, longitude). From OpenStreetMap.
VENUES = {
    "Beenleigh Library": (r"Beenleigh Library", -27.7181274, 153.2007950),
    "Greenbank Library": (r"Greenbank Library", -27.7304547, 152.9836017),
    "Jimboomba Library": (r"Jimboomba Library", -27.8295149, 153.0263608),
    "Logan Central Library": (r"Logan Central Library", -27.6427350, 153.1111272),
    "Logan Hyperdome Library": (r"Hyperdome Library", -27.6557590, 153.1713490),
    "Logan North Library": (r"Logan North Library", -27.6105850, 153.1189116),
    "Logan Village Library": (r"Logan Village Library", -27.7675406, 153.1051272),
    "Logan West Library": (r"Logan West Library", -27.6653669, 153.0427537),
    "Marsden Library": (r"Marsden Library", -27.6786693, 153.1175339),
    "Riverdale Park, Meadowbrook": (r"Riverdale Park", -27.6710354, 153.1587248),
    "Forestglen Park, Browns Plains": (r"Forestglen Park", -27.6611351, 153.0518263),
    "Underwood Park, Priestdale": (r"Funderwood Hollow|Underwood Park", -27.5989178, 153.1480577),
}

if __name__ == "__main__":
    run(
        name="Logan Libraries",
        feed_url="https://loganlibraries.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_logan",
        min_feed_events=30,
    )
