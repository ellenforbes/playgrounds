"""
Gladstone Regional Libraries kids' events -> Supabase `events_gladstone`.

Source: the library's public RSS feed. See mylibrary_feed.py for how it works and why only
events that name their venue can be used. Few name their branch so far (Jan 2027), but more
will be picked up if the library adds it.

Usage:
  python scrape_gladstone_events.py            # fetch and upload to Supabase
  python scrape_gladstone_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import run

# Name shown on the map: (pattern to look for, latitude, longitude). From the State Library's list.
VENUES = {
    "Agnes Water Library": (r"Agnes Water Library", -24.212068, 151.910282),
    "Boyne Island Library": (r"Boyne Island Library", -23.94581, 151.353704),
    "Calliope Library": (r"Calliope Library", -23.999604, 151.211367),
    "Gladstone City Library": (r"Gladstone (City )?Library", -23.841183, 151.253808),
    "Miriam Vale Library": (r"Miriam Vale Library", -24.32801, 151.559991),
    "Mt Larcom Library": (r"(Mt|Mount) Larcom Library", -23.810221, 150.978386),
    "The Precinct Library": (r"Precinct Library", -23.87023, 151.25081),
}

if __name__ == "__main__":
    run(
        name="Gladstone Regional Libraries",
        feed_url="https://gladstonelibraries.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_gladstone",
        min_feed_events=20,
    )
