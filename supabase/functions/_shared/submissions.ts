// Shared by submit-playground and review-playground.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { describePlaceEdit } from './places.ts';

export type Row = Record<string, unknown>;
export type Change = { label: string; before: string; after: string };

export const TYPES = {
  edit: { table: 'playgrounds_edits', key: 'id' },
  new: { table: 'playgrounds_new', key: 'uid' },
  place: { table: 'place_edits', key: 'id' },  // libraries and pools: see places.ts
} as const;
export type SubmissionType = keyof typeof TYPES;

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const MAX_CHARACTERS = 50_000;

// Details about the submission rather than the playground: never shown or copied to the map
const INTERNAL_FIELDS = [
  'id', 'uid', 'status', 'submitted_at', 'submitted_by_email', 'submitted_from_ip', 'created_at',
  'browser_fingerprint', 'session_id', 'user_agent', 'submission_metadata', 'last_visit_date',
  'no_cafe', 'cafe_name', 'cafe_distance_m',  // saved apart from the playground: see NEARBY CAFES
  'remove_reason',  // a suggestion to remove the playground, rather than change it
];

const LABELS: Record<string, string> = {
  bbq: 'BBQ', baby_swing: 'Baby Swings', belt_swing: 'Belt Swings', basket_swing: 'Basket Swings',
  dual_swing: 'Dual Swings', hammock: 'Hammocks', double_slide: 'Double Slides',
  triple_slide: 'Triple Slides', straight_slide: 'Straight Slides', tube_slide: 'Tube Slides',
  spiral_slide: 'Spiral Slides', metal_ladder: 'Metal Ladders', rope_ladder: 'Rope Ladders',
  spinning_pole: 'Spinning Poles', spinning_bucket: 'Spinning Buckets', merry_go_round: 'Merry Go Rounds',
  balance_beam: 'Balance Beams', spring_rocker: 'Spring Rockers', seesaw: 'Seesaws', bridge: 'Bridges',
  tunnel: 'Tunnels', trampoline: 'Trampolines', firemans_pole: 'Firemans Poles',
  hamster_wheel: 'Hamster Roller Wheels', lat: 'Latitude', lng: 'Longitude', geom: 'Map location',
};

export function reply(status: number, body: unknown) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

// Supabase provides the project's keys to functions as JSON: {"key name": "key"}
function keys(name: string): Record<string, string> {
  return JSON.parse(Deno.env.get(name) ?? '{}');
}

function secretKey(): string {
  const secrets = keys('SUPABASE_SECRET_KEYS');
  const key = secrets.default ?? Object.values(secrets)[0];
  if (!key) throw new Error('SUPABASE_SECRET_KEYS is not available');
  return key;
}

// Full access to the database and photos
export function adminClient() {
  return createClient(Deno.env.get('SUPABASE_URL')!, secretKey(), { auth: { persistSession: false } });
}

/** Handles what both functions have in common, then passes the request's JSON to `handler`. */
export function serveJson(handler: (body: Row, req: Request) => Promise<Response>) {
  Deno.serve(async (req: Request) => {
    if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS_HEADERS });
    if (req.method !== 'POST') return reply(405, { success: false, error: 'POST only' });
    if (!Object.values(keys('SUPABASE_PUBLISHABLE_KEYS')).includes(req.headers.get('apikey') ?? '')) {
      return reply(401, { success: false, error: 'Invalid API key' });
    }
    const text = await req.text();
    if (text.length > MAX_CHARACTERS) return reply(413, { success: false, error: 'Submission is too large' });
    let body;
    try {
      body = JSON.parse(text);
    } catch {
      return reply(400, { success: false, error: 'Not valid JSON' });
    }
    if (!body || typeof body !== 'object') return reply(400, { success: false, error: 'Not valid JSON' });
    try {
      return await handler(body, req);
    } catch (error) {
      console.error(error);
      return reply(500, { success: false, error: 'Something went wrong. Details are in the function logs.' });
    }
  });
}

// ===== REVIEW LINKS =====
// Each link has a code made from the project's secret key, so links can't be guessed or altered.

async function hmacKey() {
  return await crypto.subtle.importKey(
    'raw', new TextEncoder().encode(secretKey()), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign', 'verify']);
}

const linkText = (type: string, id: string) => new TextEncoder().encode(`review-playground:${type}:${id}`);

export async function signReview(type: SubmissionType, id: string): Promise<string> {
  const signature = await crypto.subtle.sign('HMAC', await hmacKey(), linkText(type, id));
  return [...new Uint8Array(signature)].map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

export async function isValidReview(type: string, id: string, code: unknown): Promise<boolean> {
  if (typeof code !== 'string' || !/^[0-9a-f]{64}$/.test(code)) return false;
  const bytes = Uint8Array.from(code.match(/../g)!, (hex) => parseInt(hex, 16));
  return await crypto.subtle.verify('HMAC', await hmacKey(), bytes, linkText(type, id));
}

// ===== NEARBY CAFES =====
// Corrections are kept in playground_cafe_edits, which the monthly OpenStreetMap import never changes.

const CAFE_WITHIN_M = 200;

/** The cafe part of a submission, tidied up. Empty if it doesn't mention the cafe. */
export function cafeFields({ no_cafe, cafe_name, cafe_distance_m }: Row): Row {
  if (no_cafe === true) return { no_cafe: true, cafe_name: null, cafe_distance_m: null };
  const name = typeof cafe_name === 'string' ? cafe_name.trim().slice(0, 100) || null : null;
  const metres = typeof cafe_distance_m === 'number' && cafe_distance_m >= 0 && cafe_distance_m <= CAFE_WITHIN_M
    ? Math.round(cafe_distance_m) : null;
  return name || metres !== null ? { no_cafe: false, cafe_name: name, cafe_distance_m: metres } : {};
}

function describeCafe(none: unknown, name: unknown, metres: unknown): string {
  return none ? 'No cafe nearby' : `${name || 'Cafe (no name)'}${metres == null ? '' : `, ${metres} m away`}`;
}

/** What an edit would change about the cafe the map shows now. */
async function describeCafeChange(supabase: ReturnType<typeof adminClient>, edit: Row): Promise<Change[]> {
  if (edit.no_cafe == null) return [];
  const [corrected, imported] = await Promise.all([
    supabase.from('playground_cafe_edits').select('*').eq('uid', edit.uid).maybeSingle(),
    supabase.from('playground_cafes').select('*').eq('uid', edit.uid).maybeSingle(),
  ]);
  if (corrected.error || imported.error) throw corrected.error ?? imported.error;
  const now = corrected.data ?? imported.data ?? { no_cafe: true };
  const before = describeCafe(now.no_cafe, now.name, now.distance_m);
  const after = describeCafe(edit.no_cafe, edit.cafe_name, edit.cafe_distance_m);
  return before === after ? [] : [{ label: 'Nearby cafe', before, after }];
}

// ===== MOVED PINS =====
// An edit has lat and lng only when it suggests a new location.

export type Point = { lat: number; lng: number };

/** The location in a submission, or null if there isn't a usable one. Must be in or near Australia. */
export function pointFrom({ lat, lng }: Row): Point | null {
  return typeof lat === 'number' && typeof lng === 'number' && lat > -45 && lat < -9 && lng > 110 && lng < 156
    ? { lat, lng } : null;
}

/** Where a playground is on the map now. The database gives its location as PostGIS's hex code for a point. */
export function currentPoint({ geom }: Row): Point | null {
  if (typeof geom !== 'string' || !/^([0-9a-f]{2}){21,}$/i.test(geom)) return null;
  const view = new DataView(Uint8Array.from(geom.match(/../g)!, (hex) => parseInt(hex, 16)).buffer);
  const littleEndian = view.getUint8(0) === 1;
  const start = view.getUint32(1, littleEndian) & 0x20000000 ? 9 : 5;  // skips the coordinate system, if it's there
  if (view.byteLength < start + 16) return null;
  return pointFrom({ lng: view.getFloat64(start, littleEndian), lat: view.getFloat64(start + 8, littleEndian) });
}

function metresBetween(a: Point, b: Point): number {
  const radians = Math.PI / 180;
  const x = (b.lng - a.lng) * radians * Math.cos((a.lat + b.lat) / 2 * radians);
  const y = (b.lat - a.lat) * radians;
  return Math.round(Math.hypot(x, y) * 6_371_000);
}

export function describeMove(to: Point, from: Point | null): Change[] {
  const text = ({ lat, lng }: Point) => `${lat.toFixed(6)}, ${lng.toFixed(6)}`;
  const metres = from && metresBetween(from, to);
  if (metres === 0) return [];
  return [{
    label: 'Map location',
    before: from ? text(from) : 'unknown',
    after: text(to) + (metres ? ` (moved ${metres} m)` : ''),
  }];
}

// ===== PLAYGROUND DETAILS =====

/** The submission's columns that belong to the playground itself. */
export function playgroundFields(submission: Row): Row {
  return Object.fromEntries(Object.entries(submission).filter(([field]) => !INTERNAL_FIELDS.includes(field)));
}

const isEmpty = (value: unknown) => value == null || value === '' || value === 0 || value === false;
// Capitals count as a change, but spaces around commas (in keywords) don't
const comparable = (value: unknown) => isEmpty(value) ? null : String(value).trim().replace(/\s*,\s*/g, ', ');
const display = (value: unknown) => isEmpty(value) ? 'empty' : value === true ? 'Yes' : String(value);

/** What the review email and page show for a submission. */
export async function describeSubmission(supabase: ReturnType<typeof adminClient>, submission: Row, current: Row): Promise<Change[]> {
  if (submission.place_id) return describePlaceEdit(submission, current);
  if (submission.remove_reason) {
    return [
      { label: 'Playground', before: 'On the map', after: 'Removed' },
      { label: 'Reason', before: '', after: String(submission.remove_reason) },
    ];
  }
  const to = current.uid ? pointFrom(submission) : null;  // new playgrounds list their latitude and longitude instead
  const { lat: _lat, lng: _lng, ...details } = submission;
  return [
    ...(to ? describeMove(to, currentPoint(current)) : []),
    ...describeChanges(to ? details : submission, current),
    ...await describeCafeChange(supabase, submission),
  ];
}

/** What an edit would change, or everything filled in for a new playground (`current` = {}). */
function describeChanges(submission: Row, current: Row): Change[] {
  return Object.entries(playgroundFields(submission))
    // An edit without a photo or location keeps the existing one
    .filter(([field, value]) => !(['photo', 'geom'].includes(field) && isEmpty(value)))
    .filter(([field, value]) => comparable(value) !== comparable(current[field]))
    .map(([field, value]) => ({
      label: LABELS[field] ?? field.replaceAll('_', ' ').replace(/\b[a-z]/g, (letter) => letter.toUpperCase()),
      before: display(current[field]),
      after: display(value),
    }));
}
