"""
Facebook events -> Supabase `events_facebook`. Runs on Ellen's computer (needs her logged-in
Chrome profile for Facebook's event search), via Windows Task Scheduler + run_local_scraper.ps1.

Replaces the old three-step manual process (s1_fbscraper -> s2_geocoder -> s3_covertjsontocsv
-> CSV upload). Steps:

  1. Search  - Facebook event search for each keyword x location (logged in, Chrome profile).
               Only collects event links.
  2. Details - opens each event page in a separate, logged-out headless Chrome. Public event
               pages embed the venue's exact coordinates, a clean address and the start time,
               so most events need no geocoding or date parsing at all. Details are cached
               between runs (FB_CACHE below), so only new events are opened each day.
               A repeating event's page only lists the dates nearest to it, so the scraper
               follows them from one date to the next to find the rest.
  3. Filter  - keeps events in the next DAYS_AHEAD days within RADIUS_KM of one of the search
               locations, with a row for each date. Events that run over several days get a row
               for each day, or one row if they run longer than MAX_DAILY_DAYS. Pages without coordinates have their address geocoded
               with OpenStreetMap Nominatim (same distance check).
  4. Upload  - replaces the table contents (title, date_timestamp, location, latitude,
               longitude, url), unless fewer than MIN_EVENTS were found.

Usage:
  python scrape_facebook_events.py --login     # one-off: open Chrome to log in to Facebook
  python scrape_facebook_events.py --dry-run   # scrape, save JSON, don't upload
  python scrape_facebook_events.py             # scrape and upload (needs SUPABASE_URL/KEY)
  options: --show (visible browser for the search step), --limit N (first N searches only)
"""
import base64
import html as htmllib
import json
import math
import os
import random
import re
import sys
import time
import urllib.parse
from datetime import datetime, timedelta, timezone

import requests
from selenium import webdriver
from selenium.common.exceptions import WebDriverException
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.common.by import By

from scraper_guard import require_min_records, require_supabase_credentials

# ---------------- settings ----------------
KEYWORDS = ["family", "story time", "rhyme time", "tots", "mothers group", "mums", "babies",
            "toddlers", "kids", "play", "playgroup", "community", "christmas market",
            "daycare open", "santa", "school holidays"]

# Facebook location id, and the centre used to check an event really is in that area
LOCATIONS = {
    "Brisbane":  {"fb_id": "102146663160831", "centre": (-27.4698, 153.0251)},
    "Newcastle": {"fb_id": "103100739730150", "centre": (-32.9283, 151.7817)},
}
RADIUS_KM = 120        # Brisbane: Gold Coast & Sunshine Coast; Newcastle: Hunter & Port Stephens
DAYS_AHEAD = 31        # matches the search's date filter
SCROLLS_PER_SEARCH = 3
MAX_DAILY_DAYS = 14    # an event running longer than this (like an exhibition) is listed once
MAX_DATE_PAGES = 12    # most extra pages to open for one repeating event
MIN_EVENTS = 20        # fail (and leave the table alone) if fewer are found
TABLE = "events_facebook"

PROFILE_DIR = os.environ.get("FB_CHROME_PROFILE",
                             os.path.join(os.path.expanduser("~"), "selenium_chrome_profile"))
PROFILE_NAME = "Profile 1"
WORK_DIR = os.path.join(os.environ.get("LOCALAPPDATA", os.path.expanduser("~")), "playgrounds-scrapers")
FB_CACHE = os.path.join(WORK_DIR, "facebook_event_cache.json")
GEOCODE_CACHE = os.path.join(WORK_DIR, "facebook_geocode_cache.json")
REFETCH_AFTER_DAYS = 7  # re-open a cached event page after this long (details can change)

NOMINATIM_URL = "https://nominatim.openstreetmap.org/search"
NOMINATIM_HEADERS = {"User-Agent": "playground-event-scraper/1.0 (events map)"}

EVENT_ID_RE = re.compile(r"/events/(\d{6,})")
LOGIN_WALL_TITLES = {"", "facebook", "log in or sign up to view", "log into facebook"}
CANCELLED_RE = re.compile(r"\bcancel+ed\b", re.I)


def haversine_km(a, b):
    lat1, lon1, lat2, lon2 = map(math.radians, (*a, *b))
    h = (math.sin((lat2 - lat1) / 2) ** 2
         + math.cos(lat1) * math.cos(lat2) * math.sin((lon2 - lon1) / 2) ** 2)
    return 6371 * 2 * math.asin(math.sqrt(h))


def nearest_location(coords):
    """(name, km) of the closest search location."""
    return min(((name, haversine_km(coords, loc["centre"])) for name, loc in LOCATIONS.items()),
               key=lambda x: x[1])


def load_json(path, default):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (FileNotFoundError, ValueError):
        return default


def save_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
    os.replace(tmp, path)


# ---------------- step 1: search ----------------
def build_search_url(keyword, fb_location_id, days=DAYS_AHEAD):
    """Facebook's event search URL: filters are a base64-encoded JSON object."""
    today = datetime.now().date()
    filters = {
        "filter_events_date_range:0": json.dumps(
            {"name": "filter_events_date", "args": f"{today}~{today + timedelta(days=days)}"},
            separators=(",", ":")),
        "rp_events_location:0": json.dumps(
            {"name": "filter_events_location", "args": fb_location_id}, separators=(",", ":")),
    }
    encoded = base64.b64encode(json.dumps(filters).encode()).decode()
    return (f"https://www.facebook.com/events/search?q={urllib.parse.quote(keyword)}"
            f"&filters={urllib.parse.quote(encoded, safe='')}")


def profile_driver(headless):
    options = Options()
    options.add_argument(f"--user-data-dir={PROFILE_DIR}")
    options.add_argument(f"--profile-directory={PROFILE_NAME}")
    options.add_argument("--window-size=1400,1000")
    options.add_argument("--disable-blink-features=AutomationControlled")
    options.add_experimental_option("excludeSwitches", ["enable-automation"])
    options.add_experimental_option("useAutomationExtension", False)
    if headless:
        options.add_argument("--headless=new")
    try:
        return webdriver.Chrome(options=options)
    except WebDriverException as e:
        sys.exit(f"❌ Could not start Chrome with the profile at {PROFILE_DIR} "
                 f"(close any Chrome window using it and retry): {e.msg}")


def is_logged_in(driver):
    driver.get("https://www.facebook.com/")
    time.sleep(4)
    return not driver.find_elements(By.CSS_SELECTOR, "input[name='email'], input[name='pass']")


def login_interactively():
    driver = profile_driver(headless=False)
    try:
        driver.get("https://www.facebook.com/")
        input("Log in to Facebook in the Chrome window (tick 'remember me'), then press Enter here...")
        print("✓ Logged in" if is_logged_in(driver) else "❌ Still not logged in")
    finally:
        driver.quit()


def search_events(headless=True, limit=None):
    """Returns {event_id: {"url", "found_in": set(location names), "keywords": set()}}."""
    driver = profile_driver(headless)
    found = {}
    try:
        if not is_logged_in(driver):
            sys.exit("❌ Not logged in to Facebook in the scraper's Chrome profile. "
                     "Run:  python scrape_facebook_events.py --login")
        searches = [(loc, kw) for loc in LOCATIONS for kw in KEYWORDS][:limit]
        for i, (loc_name, keyword) in enumerate(searches, 1):
            driver.get(build_search_url(keyword, LOCATIONS[loc_name]["fb_id"]))
            time.sleep(random.uniform(4, 6))
            for _ in range(SCROLLS_PER_SEARCH):
                driver.execute_script("window.scrollTo(0, document.body.scrollHeight)")
                time.sleep(random.uniform(2, 3.5))
            ids = set()
            for a in driver.find_elements(By.CSS_SELECTOR, "a[href*='/events/']"):
                m = EVENT_ID_RE.search(a.get_attribute("href") or "")
                if m:
                    ids.add(m.group(1))
            for event_id in ids:
                entry = found.setdefault(event_id, {
                    "url": f"https://www.facebook.com/events/{event_id}/",
                    "found_in": set(), "keywords": set()})
                entry["found_in"].add(loc_name)
                entry["keywords"].add(keyword)
            print(f"  [{i}/{len(searches)}] '{keyword}' in {loc_name}: {len(ids)} events")
    finally:
        driver.quit()
    print(f"Search found {len(found)} unique events")
    return found


# ---------------- step 2: event details ----------------
def plain_driver():
    options = Options()
    options.add_argument("--headless=new")
    options.add_argument("--window-size=1400,1000")
    options.add_argument("--disable-gpu")
    return webdriver.Chrome(options=options)


def _first(pattern, html, group=1):
    m = re.search(pattern, html)
    return m.group(group) if m else None


def _unescape(s):
    if s is None:
        return None
    try:
        return json.loads(f'"{s}"')
    except ValueError:
        return s


def parse_dates(html):
    """The dates of a repeating event that its page lists, as {event id: start}."""
    key = '"comet_neighboring_siblings":'
    at = html.find(key)
    if at < 0:
        return {}
    try:
        siblings, _ = json.JSONDecoder().raw_decode(html, at + len(key))
    except ValueError:
        return {}
    return {s["id"]: s["start_timestamp"] for s in siblings or [] if s.get("id") and s.get("start_timestamp")}


def parse_event_page(html, page_title):
    """Pull the event's own details out of the page's embedded JSON."""
    at = html.find('"event_place":')
    place = html[at:at + 1500] if at >= 0 else ""
    lat = _first(r'"location":\{"latitude":(-?[\d.]+),"longitude":-?[\d.]+', html)
    lon = _first(r'"location":\{"latitude":-?[\d.]+,"longitude":(-?[\d.]+)', html)
    title = _unescape(_first(r'<meta property="og:title" content="([^"]*)"', html))
    if not title and page_title:
        title = re.sub(r"\s*\|\s*Facebook\s*$", "", page_title)
    start = int(_first(r'"start_timestamp":(\d+)', html) or 0) or None
    return {
        "title": (title or "").strip(),
        "start_ts": start,
        "end_ts": int(_first(r'"end_timestamp":(\d+)', html) or 0) or None,
        "dates": parse_dates(html),
        "when": _unescape(_first(r'"day_time_sentence":"([^"]*)"', html)),
        "venue": _unescape(_first(r'"name":"([^"]*)"', place)),
        "address": _unescape(_first(r'"one_line_address":"([^"]*)"', html)
                             or _first(r'"contextual_name":"([^"]*)"', place)),
        "is_online": '"is_online":true' in html,
        "lat": float(lat) if lat else None,
        "lon": float(lon) if lon else None,
    }


def needs_fetch(cached, now_ts):
    if not cached or "dates" not in cached:
        return True
    if now_ts - cached.get("fetched_at", 0) > REFETCH_AFTER_DAYS * 86400:
        return True
    start = cached.get("start_ts")
    if max(cached.get("end_ts") or 0, *cached["dates"].values(), 0) > now_ts:
        return False  # still running, or its later dates are already known
    return bool(start and start < now_ts)  # recurring events move on to their next date


def follow_dates(driver, dates, until_ts):
    """Adds a repeating event's later dates, by opening the last one known until there are no more."""
    opened = set()
    while dates and len(opened) < MAX_DATE_PAGES:
        last = max(dates, key=dates.get)
        if last in opened or dates[last] > until_ts:
            return
        opened.add(last)
        driver.get(f"https://www.facebook.com/events/{last}/")
        time.sleep(random.uniform(3, 4.5))
        dates.update(parse_dates(driver.page_source))


def _open_pages(driver, event_ids, found, cache, now_ts, label):
    """Open each event page; returns the ids that hit Facebook's login wall."""
    walled = []
    for i, event_id in enumerate(event_ids, 1):
        try:
            driver.get(found[event_id]["url"])
            time.sleep(random.uniform(3, 4.5))
            details = parse_event_page(driver.page_source, driver.title)
        except WebDriverException as e:
            print(f"  ⚠️ {found[event_id]['url']}: {e.msg[:80]}")
            continue
        if details["title"].strip().lower() in LOGIN_WALL_TITLES or not details["start_ts"]:
            walled.append(event_id)  # not cached, so it's retried
            continue
        try:
            # Far enough ahead to last until the page is opened again
            follow_dates(driver, details["dates"], now_ts + (DAYS_AHEAD + REFETCH_AFTER_DAYS) * 86400)
        except WebDriverException as e:
            print(f"  ⚠️ later dates of {found[event_id]['url']}: {e.msg[:80]}")
        details["fetched_at"] = now_ts
        cache[event_id] = {**cache.get(event_id, {}), **details}
        if i % 25 == 0:
            print(f"  {label}: {i}/{len(event_ids)} pages")
            save_json(FB_CACHE, cache)
    return walled


def fetch_details(found, cache):
    now_ts = int(time.time())
    # forget events last seen over 60 days ago
    for event_id in [k for k, v in cache.items() if now_ts - v.get("fetched_at", 0) > 60 * 86400]:
        del cache[event_id]

    todo = [eid for eid in found if needs_fetch(cache.get(eid), now_ts)]
    print(f"Opening {len(todo)} event pages ({len(found) - len(todo)} cached)")
    if not todo:
        return
    # Public event pages open logged out; the rest show a login wall and are retried
    # with the logged-in profile.
    driver = plain_driver()
    try:
        walled = _open_pages(driver, todo, found, cache, now_ts, "logged out")
    finally:
        driver.quit()
        save_json(FB_CACHE, cache)
    if walled:
        print(f"Retrying {len(walled)} login-only event pages with the Facebook profile")
        driver = profile_driver(headless=True)
        try:
            still = _open_pages(driver, walled, found, cache, now_ts, "logged in")
            if still:
                print(f"  {len(still)} event pages still had no details")
        finally:
            driver.quit()
            save_json(FB_CACHE, cache)


# ---------------- step 3: geocode fallback + filter ----------------
def geocode(address, geo_cache, last_call=[0.0]):
    """Nominatim lookup (cached; max 1 request/second). Returns (lat, lon) or None."""
    key = address.strip().lower()
    if key in geo_cache:
        return tuple(geo_cache[key]) if geo_cache[key] else None
    wait = last_call[0] + 1.1 - time.time()
    if wait > 0:
        time.sleep(wait)
    try:
        r = requests.get(NOMINATIM_URL, headers=NOMINATIM_HEADERS, timeout=30,
                         params={"q": address, "format": "jsonv2", "limit": 1, "countrycodes": "au"})
        hits = r.json() if r.ok else []
    except (requests.RequestException, ValueError):
        return None  # don't cache network failures
    finally:
        last_call[0] = time.time()
    coords = (float(hits[0]["lat"]), float(hits[0]["lon"])) if hits else None
    geo_cache[key] = coords
    return coords


def event_dates(event_id, details, now_ts):
    """[(event id, start)] for each date of a repeating event, or each day of one that runs over several."""
    start, end = details["start_ts"], details.get("end_ts") or 0
    dates = details.get("dates") or {}
    if dates:
        if start not in dates.values():
            dates = {event_id: start, **dates}
        return sorted(dates.items(), key=lambda d: d[1])
    days = (end - start) // 86400
    if days < 1:
        return [(event_id, start)]
    each_day = [(event_id, start + day * 86400) for day in range(days + 1)]
    if days <= MAX_DAILY_DAYS:
        return each_day
    return [next((d for d in each_day if d[1] > now_ts), each_day[-1])]


def build_rows(found, cache):
    geo_cache = load_json(GEOCODE_CACHE, {})
    now = datetime.now(timezone.utc)
    horizon = now + timedelta(days=DAYS_AHEAD)
    rows, seen = [], set()
    skipped = {"no details": 0, "online": 0, "no time": 0, "out of date range": 0,
                         "no location": 0, "too far away": 0, "cancelled": 0}
    for event_id, hit in found.items():
        d = cache.get(event_id)
        if not d or not d.get("title"):
            skipped["no details"] += 1
            continue
        if CANCELLED_RE.search(d["title"]):
            skipped["cancelled"] += 1
            continue
        if d.get("is_online") and d.get("lat") is None:
            skipped["online"] += 1
            continue
        if not d.get("start_ts"):
            skipped["no time"] += 1
            continue
        starts = [(date_id, datetime.fromtimestamp(ts, timezone.utc)) for date_id, ts in event_dates(event_id, d, now.timestamp())]
        starts = [(date_id, start) for date_id, start in starts if now - timedelta(hours=2) <= start <= horizon]
        if not starts:
            skipped["out of date range"] += 1
            continue

        coords = (d["lat"], d["lon"]) if d.get("lat") is not None else None
        if coords is None and d.get("address"):
            coords = geocode(d["address"], geo_cache)
        if coords is None:
            skipped["no location"] += 1
            continue
        if nearest_location(coords)[1] > RADIUS_KM:
            skipped["too far away"] += 1
            continue

        location = d.get("address") or d.get("venue") or ""
        venue_is_address = bool(re.match(r"\d", d.get("venue") or "")
                                or re.search(r"\b(QLD|NSW|Australia)\b", d.get("venue") or ""))
        if (d.get("venue") and d.get("address") and not venue_is_address
                and d["venue"] not in d["address"]):
            location = f"{d['venue']}, {d['address']}"
        for date_id, start in starts:
            if (date_id, start) in seen:  # the search can find a repeating event and one of its dates
                continue
            seen.add((date_id, start))
            rows.append({
                "title": htmllib.unescape(d["title"]),
                "date_timestamp": start.isoformat(),
                "location": location,
                "latitude": round(coords[0], 7),
                "longitude": round(coords[1], 7),
                "url": f"https://www.facebook.com/events/{date_id}/",
            })
    save_json(GEOCODE_CACHE, geo_cache)
    print(f"Kept {len(rows)} dates from {len(found) - sum(skipped.values())} events; skipped {skipped}")
    return rows


# ---------------- step 4: upload ----------------
def upload(rows, supabase_url, supabase_key):
    from supabase import create_client

    require_min_records(rows, MIN_EVENTS, "Facebook events")
    supabase = create_client(supabase_url, supabase_key)
    print(f"Clearing existing records from {TABLE}...")
    supabase.table(TABLE).delete().neq("title", "").execute()
    print(f"Inserting {len(rows)} records...")
    supabase.table(TABLE).insert(rows).execute()
    print(f"Uploaded {len(rows)} records to {TABLE}")


def main():
    args = sys.argv[1:]
    if "--login" in args:
        login_interactively()
        return
    limit = int(args[args.index("--limit") + 1]) if "--limit" in args else None

    found = search_events(headless="--show" not in args, limit=limit)
    cache = load_json(FB_CACHE, {})
    fetch_details(found, cache)
    rows = build_rows(found, cache)

    out = os.path.join(WORK_DIR, "facebook_events.json")
    save_json(out, rows)
    print(f"Saved {len(rows)} events to {out}")
    if "--dry-run" in args:
        return

    supabase_url, supabase_key = require_supabase_credentials()
    upload(rows, supabase_url, supabase_key)


if __name__ == "__main__":
    main()
