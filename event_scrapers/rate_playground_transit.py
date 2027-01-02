"""
rate_playground_transit.py
Gives every playground a public transport rating and saves it in the playground_transit table.
Buses, trains, trams and ferries all count.

    Fantastic a service at least every 15 minutes, with a stop within 200 m
    Great     a service at least every 15 minutes, with a stop within 400 m
    Good      at least every 30 minutes within 400 m
    Okay      at least hourly within 800 m
    Poor      a stop within 400 m, but nothing that runs hourly
    Terrible  no stop within 400 m, and nothing hourly within 800 m

How often a service runs is measured per route, direction and stop, from 7am to 7pm on a normal
weekday (see FREQUENCY). Trains are the exception: one line is split into many route codes, so all
trains in the same direction at a station count together. Distances are straight lines from the
playground's pin. NSW school buses, rail replacement buses and long-distance coaches aren't counted.

Timetables: Translink (south-east Queensland and its regional towns) and Transport for NSW, both free to
reuse with credit. A council where no playground has a stop within 800 m is left unrated, because its buses
may just be missing from these timetables.

    python rate_playground_transit.py                  update Supabase
    python rate_playground_transit.py --preview x.csv  save the ratings to a file instead

Needs SUPABASE_URL and SUPABASE_KEY.
"""

import collections
import csv
import datetime as dt
import io
import math
import os
import struct
import sys
import tempfile
import urllib.request
import zipfile

from scraper_guard import require_min_records, require_supabase_credentials

# Cairns, Townsville, Mackay, Toowoomba, Rockhampton, Bundaberg, Gladstone, Innisfail, Maryborough-Hervey Bay,
# Whitsunday, Gympie, Kilcoy, Warwick, Bowen, Magnetic Island and North Stradbroke Island
TRANSLINK = 'SEQ CNS TSV MKY TWB RKY BUN GLT INN MHB WHT GYM KIL WAR BOW MAG NSI'.split()
FEEDS = {
    **{area: f'https://gtfsrt.api.translink.com.au/GTFS/{area}_GTFS.zip' for area in TRANSLINK},
    'NSW': 'https://opendata.transport.nsw.gov.au/data/dataset/d1f68d4f-b778-44df-9823-cf2fa922e47f/'
           'resource/67974f14-01bf-47b7-bfa5-c7f2f8a950ca/download/full_greater_sydney_gtfs_static_0.zip',
}
TABLE = 'playground_transit'
MIN_PLAYGROUNDS = 1000
NO_TIMETABLE = {'Unincorporated ACT'}  # council areas neither timetable covers; left unrated

CLOSE_M, NEAR_M, FAR_M = 200, 400, 800
DAY_START, DAY_END = 7 * 60, 19 * 60
# minutes: (fewest services from 7am to 7pm, longest wait allowed). There is a little slack, because even
# Brisbane's 15-minute routes have the odd 20-minute gap when the timetable changes between peak and off-peak.
FREQUENCY = {15: (44, 25), 30: (22, 45), 60: (11, 80)}

WEEKDAYS = 'monday tuesday wednesday thursday friday saturday sunday'.split()


def rows(archive, name):
    return csv.DictReader(io.TextIOWrapper(archive.open(name), 'utf-8-sig'))


def mode_of(route_type):
    """Bus, Train, Tram or Ferry, or None if it isn't counted."""
    t = int(route_type)
    if t == 3 or (700 <= t < 800 and t not in (712, 714)):  # 712 = school bus, 714 = rail replacement bus
        return 'Bus'
    if t in (1, 2) or 100 <= t < 200 or 400 <= t < 500:
        return 'Train'
    if t == 0 or 900 <= t < 1000:
        return 'Tram'
    if t == 4 or 1000 <= t < 1100:
        return 'Ferry'
    return None


def metres(lat1, lng1, lat2, lng2):
    x = (lng1 - lng2) * 111320 * math.cos(math.radians((lat1 + lat2) / 2))
    return math.hypot(x, (lat1 - lat2) * 110800)


def pick_weekday(archive, trips_per_service):
    """The Tuesday, Wednesday or Thursday with the most typical number of trips, and its services."""
    calendar = list(rows(archive, 'calendar.txt'))
    changes = collections.defaultdict(list)
    if 'calendar_dates.txt' in archive.namelist():
        for r in rows(archive, 'calendar_dates.txt'):
            changes[r['date']].append((r['service_id'], r['exception_type']))
    days = {}
    for i in range(1, 71):
        day = dt.date.today() + dt.timedelta(i)
        if day.weekday() not in (1, 2, 3):
            continue
        text = day.strftime('%Y%m%d')
        running = {r['service_id'] for r in calendar
                   if r[WEEKDAYS[day.weekday()]] == '1' and r['start_date'] <= text <= r['end_date']}
        for service, change in changes[text]:
            (running.add if change == '1' else running.discard)(service)
        count = sum(trips_per_service[s] for s in running)
        if count:
            days[day] = (count, running)
    if not days:
        sys.exit('❌ No weekday services found in the timetable. Not updating Supabase.')
    counts = sorted(c for c, _ in days.values())
    typical = counts[len(counts) // 2]
    day = min(days, key=lambda d: (abs(days[d][0] - typical), -d.toordinal()))
    return day, days[day][1]


def frequency(times):
    """(15, 30, 60 or None, number of services) for the minutes of the day something calls at a stop."""
    day = sorted(t for t in times if DAY_START <= t <= DAY_END)
    edges = [DAY_START, *day, DAY_END]
    longest = max(b - a for a, b in zip(edges, edges[1:]))
    for minutes, (fewest, wait) in FREQUENCY.items():
        if len(day) >= fewest and longest <= wait:
            return minutes, len(day)
    return None, len(day)


def read_feed(path, playgrounds):
    """Stops near any playground: [(lat, lng, name, {(mode, route): (frequency, services)})], and the day used."""
    archive = zipfile.ZipFile(path)
    grid = {(round(p['lat'] * 100) + i, round(p['lng'] * 100) + j)
            for p in playgrounds for i in (-1, 0, 1) for j in (-1, 0, 1)}
    stops, station = {}, {}
    for r in rows(archive, 'stops.txt'):
        if r['stop_lat'] and r['stop_lon']:
            lat, lng = float(r['stop_lat']), float(r['stop_lon'])
            if (round(lat * 100), round(lng * 100)) in grid:
                stops[r['stop_id']] = (lat, lng, r['stop_name'])
                station[r['stop_id']] = r.get('parent_station') or r['stop_id']

    routes = {}
    for r in rows(archive, 'routes.txt'):
        mode = mode_of(r['route_type'])
        if mode:
            routes[r['route_id']] = (mode, None if mode == 'Train' else r['route_short_name'] or r['route_long_name'])
    trips, per_service = {}, collections.Counter()
    for r in rows(archive, 'trips.txt'):
        if r['route_id'] in routes:
            trips[r['trip_id']] = (r['service_id'], routes[r['route_id']], r.get('direction_id', ''))
            per_service[r['service_id']] += 1
    day, running = pick_weekday(archive, per_service)

    calls, places = collections.defaultdict(set), collections.defaultdict(set)
    reader = csv.reader(io.TextIOWrapper(archive.open('stop_times.txt'), 'utf-8-sig'))
    head = next(reader)
    trip_i, time_i, stop_i = (head.index(h) for h in ('trip_id', 'departure_time', 'stop_id'))
    for r in reader:
        if r[stop_i] in stops and r[trip_i] in trips:
            service, route, direction = trips[r[trip_i]]
            # Platforms of a station or wharf are counted together, but bus stops are kept apart
            place = r[stop_i] if route[0] == 'Bus' else station[r[stop_i]] + ' ' + route[0]
            places[r[stop_i]].add(place)
            if service in running and r[time_i]:
                hours, minutes = r[time_i].split(':')[:2]
                calls[place, route, direction].add(int(hours) * 60 + int(minutes))

    best = collections.defaultdict(dict)
    for (place, route, _), times in calls.items():
        found = frequency(times)
        if route not in best[place] or (found[0] or 999, -found[1]) < (best[place][route][0] or 999, -best[place][route][1]):
            best[place][route] = found
    return [(*stops[s], {route: found for p in at for route, found in best[p].items()}) for s, at in places.items()], day


def rate(lat, lng, near_stops):
    """The rating, and the route and stop behind it."""
    near = [(metres(lat, lng, s[0], s[1]), s) for s in near_stops]
    near = sorted((n for n in near if n[0] <= FAR_M), key=lambda n: n[0])
    options = [(minutes, distance, -services, mode, route or '', stop[2])
               for distance, stop in near for (mode, route), (minutes, services) in stop[3].items() if minutes]
    result = {'rating': 'Terrible', 'mode': None, 'route': None, 'every_minutes': None, 'stop': None, 'stop_distance_m': None,
              'nearest_stop_m': round(near[0][0]) if near else None}
    for rating, frequent, within in (('Fantastic', 15, CLOSE_M), ('Great', 15, NEAR_M), ('Good', 30, NEAR_M), ('Okay', 60, FAR_M)):
        matches = [o for o in options if o[0] <= frequent and o[1] <= within]
        if matches:
            minutes, distance, _, mode, route, stop = min(matches)
            return {**result, 'rating': rating, 'mode': mode, 'route': route or None, 'every_minutes': minutes, 'stop': stop,
                    'stop_distance_m': round(distance)}
    if near and near[0][0] <= NEAR_M:
        result.update(rating='Poor', stop=near[0][1][2], stop_distance_m=round(near[0][0]))
    return result


def rate_all(playgrounds, feed_paths):
    """[{uid, rating, ...}] for playgrounds with uid, lat, lng and lga."""
    cells, days = collections.defaultdict(list), {}
    for name, path in feed_paths.items():
        stops, days[name] = read_feed(path, playgrounds)
        print(f'{name}: {len(stops)} stops near playgrounds, using the timetable for {days[name]:%A %d %B %Y}')
        for s in stops:
            cells[round(s[0] * 100), round(s[1] * 100)].append(s)
    ratings = []
    for p in playgrounds:
        if p['lga'] in NO_TIMETABLE:
            continue
        y, x = round(p['lat'] * 100), round(p['lng'] * 100)
        near = [s for i in (-1, 0, 1) for j in (-1, 0, 1) for s in cells.get((y + i, x + j), ())]
        ratings.append({'uid': p['uid'], **rate(p['lat'], p['lng'], near)})
    lga = {p['uid']: p['lga'] for p in playgrounds}
    covered = {lga[r['uid']] for r in ratings if r['nearest_stop_m'] is not None}
    print('Left unrated, no stops found:', ', '.join(sorted({str(p['lga']) for p in playgrounds} - covered)) or 'none')
    return [r for r in ratings if lga[r['uid']] in covered]


def load_playgrounds(supabase):
    found = []
    while True:
        page = (supabase.table('playgrounds_main').select('uid,lga,geom').order('uid')
                .range(len(found), len(found) + 999).execute().data)
        found += page
        if not page:
            break
    playgrounds = []
    for r in found:
        if r['geom']:
            lng, lat = struct.unpack('<dd', bytes.fromhex(r['geom'])[9:25])
            playgrounds.append({'uid': r['uid'], 'lga': r['lga'], 'lat': lat, 'lng': lng})
    return playgrounds


def main():
    from supabase import create_client
    supabase = create_client(*require_supabase_credentials())
    playgrounds = load_playgrounds(supabase)
    require_min_records(playgrounds, MIN_PLAYGROUNDS, 'Playgrounds')

    with tempfile.TemporaryDirectory() as folder:
        paths = {}
        for name, url in FEEDS.items():
            paths[name] = os.path.join(folder, name + '.zip')
            urllib.request.urlretrieve(url, paths[name])
        ratings = rate_all(playgrounds, paths)

    print(dict(collections.Counter(r['rating'] for r in ratings)))
    if '--preview' in sys.argv:
        with open(sys.argv[sys.argv.index('--preview') + 1], 'w', newline='', encoding='utf-8-sig') as f:
            writer = csv.DictWriter(f, list(ratings[0]))
            writer.writeheader()
            writer.writerows(ratings)
        return

    started = dt.datetime.now(dt.timezone.utc).isoformat()
    for r in ratings:
        r['updated_at'] = started
    for i in range(0, len(ratings), 500):
        supabase.table(TABLE).upsert(ratings[i:i + 500]).execute()
    supabase.table(TABLE).delete().lt('updated_at', started).execute()  # playgrounds that no longer exist
    print(f'✓ Saved {len(ratings)} ratings')


if __name__ == '__main__':
    main()
