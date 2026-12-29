"""
City of Moreton Bay Libraries kids' events -> Supabase `events_moretonbay`.

Source: the library's public RSS feed. See mylibrary_feed.py for how it works and why only
events that name their venue can be used. For now that's mostly the "Park Tales" outdoor
storytimes, which have the park in the title. The branch sessions (Storytime, Baby Rhyme Time
and so on) don't say which library they're at, but will be picked up if that's added.

Usage:
  python scrape_moretonbay_events.py            # fetch and upload to Supabase
  python scrape_moretonbay_events.py --dry-run  # fetch only, write a CSV preview
"""

from mylibrary_feed import run

# Name shown on the map: (pattern to look for, latitude, longitude). From OpenStreetMap.
VENUES = {
    "Albany Creek Library": (r"Albany Creek Library", -27.3447541, 152.9681453),
    "Arana Hills Library": (r"Arana Hills Library", -27.3946662, 152.9488870),
    "Bribie Island Library": (r"Bribie Island Library", -27.0835440, 153.1591990),
    "Burpengary Library": (r"Burpengary Library", -27.1552375, 152.9672843),
    "Caboolture Library": (r"Caboolture Library", -27.0837296, 152.9503989),
    "Deception Bay Library": (r"Deception Bay Library", -27.1851059, 153.0294431),
    "North Lakes Library": (r"North Lakes Library", -27.2388076, 153.0173479),
    "Redcliffe Library": (r"Redcliffe Library", -27.2252414, 153.1109530),
    "Strathpine Library": (r"Strathpine Library", -27.3119496, 152.9904574),
    "Woodford Library": (r"Woodford Library", -26.9543774, 152.7784110),
    # Park Tales
    "All Abilities Playground, Arana Hills": (r"All Abilities Playground", -27.3967378, 152.9642714),
    "Ambrose Tilney Park, Woodford": (r"Ambrose Tilney Park", -26.9537474, 152.7802689),
    "Blatchford Reserve, Murrumba Downs": (r"Blatchford Reserve", -27.2596648, 153.0031136),  # the street
    "Brennan Park, Bongaree": (r"Brennan Park", -27.0849847, 153.1588862),
    "Central Lakes Park, Caboolture": (r"Central Lakes Park", -27.0776698, 152.9731605),
    "Clayton Park, Beachmere": (r"Clayton Park", -27.1306325, 153.0521229),
    "CREEC Playground, Burpengary": (r"CREEC", -27.1638840, 152.9378541),
    "Kumbartcho Sanctuary, Eatons Hill": (r"Kumbartcho", -27.3463017, 152.9408170),
    "Norfolk Lakes Park, Narangba": (r"Norfolk Lakes Park", -27.1725913, 152.9480092),
    "Pine Rivers Park, Strathpine": (r"Pine Rivers Park", -27.3132693, 152.9968866),
    "Roderick A Cruice Park, Dayboro": (r"Roderick A\.? Cruice Park", -27.1954093, 152.8253372),
    "Scarborough Beach Park, Redcliffe": (r"Scarborough Beach Park", -27.2004473, 153.1152841),
    "Spinnaker Park, Newport": (r"Spinnaker Park", -27.2169554, 153.0796862),  # the street
    "Symphony Crescent Park, Burpengary": (r"Symphony Crescent Park", -27.1650306, 152.9659283),
}

if __name__ == "__main__":
    run(
        name="Moreton Bay Libraries",
        feed_url="https://moretonbay.events.mylibrary.digital/rss",
        venues=VENUES,
        table="events_moretonbay",
        min_feed_events=50,
    )
