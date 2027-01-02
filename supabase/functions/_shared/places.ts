// Edits to libraries and pools. Only the details listed here can be changed from the website.
// The website's form has the same lists: see PLACE_FORMS in script.js.
import { type Change, describeMove, pointFrom, type Row } from './submissions.ts';

type Field = { label: string; required?: boolean; max?: number; url?: boolean; options?: Map<unknown, string> };

const TEXT_FIELDS: Record<string, Field> = {
  name: { label: 'Name', required: true },
  address: { label: 'Address' },
  council: { label: 'Council', required: true },
  website: { label: 'Website', max: 500, url: true },
};

export const PLACES: Record<string, { table: string; fields: Record<string, Field> }> = {
  library: {
    table: 'libraries',
    fields: { ...TEXT_FIELDS, open: { label: 'Opening hours', max: 2000 } },
  },
  pool: {
    table: 'pools',
    fields: {
      ...TEXT_FIELDS,
      category: {
        label: 'Type', required: true,
        options: new Map([
          ['council', 'Council pool'], ['private', 'Private pool'], ['private home', 'Private home'],
          ['school pool with swim school', 'School pool with swim school'],
        ]),
      },
      learn_to_swim: { label: 'Learn to swim lessons', options: new Map<unknown, string>([[true, 'Yes'], [false, 'No']]) },
      indoor_outdoor: {
        label: 'Indoor or outdoor', options: new Map([['indoor', 'Indoor'], ['outdoor', 'Outdoor'], ['both', 'Both']]),
      },
      season: {
        label: 'Season', options: new Map([['year-round', 'Open all year'], ['seasonal', 'Closes for part of the year']]),
      },
      status: {
        label: 'Status', required: true,
        options: new Map([
          ['open', 'Open'], ['closed', 'Closed'], ['being rebuilt', 'Closed while it is rebuilt'], ['unknown', 'Not known'],
        ]),
      },
    },
  },
};

/** A detail with spaces and line endings tidied, or null if it's empty. Some libraries say '<Null>' for empty. */
function tidy(value: unknown): unknown {
  if (typeof value !== 'string') return value ?? null;
  const text = value.replace(/\r\n?/g, '\n').trim();
  return text === '' || text === '<Null>' ? null : text;
}

/** Only the details that would really change, ready to save. Throws a message for the sender if one isn't valid. */
export function placeChanges(kind: string, suggested: Row, current: Row): Row {
  const changes: Row = {};
  for (const [name, { label, required, max = 300, url, options }] of Object.entries(PLACES[kind].fields)) {
    if (!Object.hasOwn(suggested, name)) continue;
    const value = tidy(suggested[name]);
    if (value === tidy(current[name])) continue;
    if (value === null ? required : options ? !options.has(value) : typeof value !== 'string') {
      throw new Error(`${label} ${value === null ? "can't be empty" : "isn't valid"}`);
    }
    if (typeof value === 'string' && value.length > max) throw new Error(`${label} is too long`);
    if (url && value !== null && !/^https?:\/\/[^\s"'<>]+$/i.test(String(value))) {
      throw new Error('The website must start with http:// or https://');
    }
    changes[name] = value;
  }
  const { lat, lng } = suggested;
  if (lat != null || lng != null) {
    const point = pointFrom({ lat, lng });
    if (!point) throw new Error('The new location must be in Australia');
    if (point.lat !== current.latitude || point.lng !== current.longitude) {
      Object.assign(changes, { latitude: point.lat, longitude: point.lng });
    }
  }
  return changes;
}

/** Where the library or pool is on the map now. */
export const placePoint = ({ latitude, longitude }: Row) => pointFrom({ lat: latitude, lng: longitude });

/** What the review email and page show. */
export function describePlaceEdit({ kind, changes, remove_reason }: Row, current: Row): Change[] {
  const noun = String(kind);
  if (remove_reason) {
    return [
      { label: noun === 'pool' ? 'Pool' : 'Library', before: 'On the map', after: 'Removed' },
      { label: 'Reason', before: '', after: String(remove_reason) },
    ];
  }
  const edit = (changes ?? {}) as Row;
  const to = placePoint(edit);
  const details = Object.entries(PLACES[noun].fields).filter(([name]) => Object.hasOwn(edit, name));
  return [
    ...(to ? describeMove(to, placePoint(current)) : []),
    ...details.map(([name, { label, options }]) => {
      const show = (value: unknown) => {
        const tidied = tidy(value);
        return tidied === null ? 'empty' : options?.get(tidied) ?? String(tidied);
      };
      return { label, before: show(current[name]), after: show(edit[name]) };
    }).filter(({ before, after }) => before !== after),
  ];
}
