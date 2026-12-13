"""
Find Eventbrite organisers that run baby / kid / family / mum events, to add to
ORGANIZER_IDS in eventbrite_common.py.

The Eventbrite API has no public event search, so the scraper can only list events
for organisers we already know. This script reads Eventbrite's public "browse" pages
(e.g. /d/australia--brisbane-city/kids--events/) for each place and search term,
groups the events by organiser, and ranks organisers by how many of their event
titles look family-related. It prints a shortlist with names; review it by hand
before adding IDs (pubs, hotels, adult courses etc. also appear in the results).

Not run by GitHub Actions - run it locally now and then:
    python discover_eventbrite_organisers.py
    python discover_eventbrite_organisers.py --places australia--brisbane-city --pages 5
"""

import argparse
import html
import json
import re
import time
from collections import defaultdict

import requests

from eventbrite_common import ORGANIZER_IDS

USER_AGENT = ('Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
              '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36')

DEFAULT_PLACES = [
    'australia--brisbane-city', 'australia--logan-city', 'australia--ipswich',
    'australia--redcliffe', 'australia--gold-coast', 'australia--sunshine-coast',
]
DEFAULT_TERMS = [
    'kids', 'baby', 'babies', 'toddler', 'family', 'children', 'mums', 'mothers',
    'parents', 'parenting', 'playgroup', 'storytime', 'school-holidays',
    'mum-and-baby', 'prenatal', 'postnatal',
]

# Used only to rank organisers here (stricter than the scraper's FAMILY_KEYWORDS)
FAMILY_TITLE = re.compile(
    r"\b(bab(y|ies)|bubs?|bubba|toddlers?|kids?|kid's|children|child|famil(y|ies)|"
    r"mum(s|my|mies)?|mothers?|moms?|parent(s|ing)?|newborns?|pregnan\w*|prenatal|"
    r"postnatal|antenatal|playgroup|story ?time|rhyme ?time|school holidays?|preschool|"
    r"junior|little ones|tots?|teens?|tweens?)\b", re.I)


def server_data(page_html):
    """The event data is embedded in the page as window.__SERVER_DATA__ = {...}"""
    marker = 'window.__SERVER_DATA__ = '
    i = page_html.find(marker)
    if i < 0:
        return None
    return json.JSONDecoder().raw_decode(page_html[i + len(marker):])[0]


def find_events(obj, found):
    """Collect every dict in the data that looks like an event"""
    if isinstance(obj, dict):
        if 'primary_organizer_id' in obj and 'name' in obj:
            found.append(obj)
        for v in obj.values():
            find_events(v, found)
    elif isinstance(obj, list):
        for v in obj:
            find_events(v, found)


def collect_events(session, places, terms, pages, delay):
    events = {}
    for place in places:
        for term in terms:
            for page in range(1, pages + 1):
                url = f'https://www.eventbrite.com.au/d/{place}/{term}--events/?page={page}'
                found = []
                try:
                    r = session.get(url, timeout=40)
                    data = server_data(r.text) if r.ok else None
                    if data:
                        find_events(data, found)
                except requests.RequestException as e:
                    print(f'  ⚠ {url}: {e}')
                new = 0
                for e in found:
                    key = e.get('id') or e.get('url')
                    if key not in events:
                        events[key] = e
                        new += 1
                print(f'  {place}/{term} page {page}: {len(found)} events, {new} new')
                if not found or new == 0:
                    break  # no more results for this search
                time.sleep(delay)
    return list(events.values())


def rank_organisers(events):
    by_org = defaultdict(list)
    for e in events:
        by_org[e['primary_organizer_id']].append(e)
    rows = []
    for org_id, org_events in by_org.items():
        family = [e for e in org_events
                  if FAMILY_TITLE.search(f"{e.get('name') or ''} {e.get('summary') or ''}")]
        places = sorted({((e.get('primary_venue') or {}).get('address') or {}).get('city') or
                         ('online' if e.get('is_online_event') else '?') for e in org_events})
        rows.append({'id': org_id, 'family': len(family), 'total': len(org_events),
                     'places': places, 'titles': [e['name'] for e in org_events]})
    rows.sort(key=lambda r: (-r['family'], -r['total']))
    return rows


def organiser_name(session, org_id):
    try:
        r = session.get(f'https://www.eventbrite.com.au/o/{org_id}', timeout=30)
        m = re.search(r'og:title" content="([^"]*)', r.text)
        return html.unescape(m.group(1)) if m else '?'
    except requests.RequestException:
        return '?'


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    parser.add_argument('--places', nargs='+', default=DEFAULT_PLACES,
                        help='Eventbrite place slugs (as in eventbrite.com.au/d/<place>/...)')
    parser.add_argument('--terms', nargs='+', default=DEFAULT_TERMS, help='search terms')
    parser.add_argument('--pages', type=int, default=3, help='result pages per search (20 events each)')
    parser.add_argument('--min-family', type=int, default=2,
                        help='only list organisers with at least this many family-looking events')
    parser.add_argument('--delay', type=float, default=1.0, help='seconds between requests')
    parser.add_argument('--save', help='optional path to save the raw events as JSON')
    args = parser.parse_args()

    session = requests.Session()
    session.headers.update({'User-Agent': USER_AGENT, 'Accept-Language': 'en-AU,en;q=0.9'})

    print('Searching Eventbrite...')
    events = collect_events(session, args.places, args.terms, args.pages, args.delay)
    print(f'\n{len(events)} events found')
    if args.save:
        with open(args.save, 'w', encoding='utf-8') as f:
            json.dump(events, f)

    existing = set(ORGANIZER_IDS)
    rows = [r for r in rank_organisers(events) if r['family'] >= args.min_family]
    print(f'{len(rows)} organisers with at least {args.min_family} family-looking events '
          f'({sum(r["id"] in existing for r in rows)} already in ORGANIZER_IDS)\n')

    for r in rows:
        if r['id'] in existing:
            print(f"= {r['id']}  (already in ORGANIZER_IDS)  {r['family']}/{r['total']} family")
            continue
        name = organiser_name(session, r['id'])
        time.sleep(args.delay)
        print(f"+ {r['id']}  {name}  -  {r['family']}/{r['total']} family  -  {', '.join(r['places'])[:80]}")
        for title in r['titles'][:4]:
            print(f'      {title[:90]}')

    print('\nReview the "+" organisers above and add suitable ones to ORGANIZER_IDS in '
          'eventbrite_common.py as:  "<id>",  # <name> (<what they run>)')


if __name__ == '__main__':
    main()
