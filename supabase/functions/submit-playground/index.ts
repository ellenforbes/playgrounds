// Saves a playground submission or edit from the website for review, adding the sender's IP
// address. Called by postToEdgeFunction() in script.js.
//
// Replaces get-ip-on-submit, whose code could no longer be viewed in Supabase. Deploy with
// "Verify JWT" off: the publishable key is checked below instead.

const TABLES = ['playgrounds_new', 'playgrounds_edits'];
const MAX_CHARACTERS = 50_000;

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function reply(status: number, body: unknown) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, 'Content-Type': 'application/json' },
  });
}

// Supabase provides the project's keys to functions as JSON: {"key name": "key"}
function keys(name: string): string[] {
  return Object.values(JSON.parse(Deno.env.get(name) ?? '{}'));
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS_HEADERS });
  if (req.method !== 'POST') return reply(405, { success: false, error: 'POST only' });
  if (!keys('SUPABASE_PUBLISHABLE_KEYS').includes(req.headers.get('apikey') ?? '')) {
    return reply(401, { success: false, error: 'Invalid API key' });
  }

  const text = await req.text();
  if (text.length > MAX_CHARACTERS) return reply(413, { success: false, error: 'Submission is too large' });

  let body;
  try {
    body = JSON.parse(text);
  } catch {
    return reply(400, { success: false, error: 'Submission is not valid JSON' });
  }
  const { table, data } = body ?? {};
  if (!TABLES.includes(table) || !data || typeof data !== 'object' || Array.isArray(data)) {
    return reply(400, { success: false, error: 'Invalid submission' });
  }

  // Set here so they can't be chosen by the sender
  const { id: _id, created_at: _createdAt, ...fields } = data;
  const row = {
    ...fields,
    status: 'pending',
    submitted_from_ip: req.headers.get('x-forwarded-for')?.split(',')[0].trim() || null,
  };

  const [secretKey] = keys('SUPABASE_SECRET_KEYS');
  if (!secretKey) {
    console.error('SUPABASE_SECRET_KEYS is not available');
    return reply(500, { success: false, error: 'Could not save the submission' });
  }
  const response = await fetch(`${Deno.env.get('SUPABASE_URL')}/rest/v1/${table}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', apikey: secretKey, Prefer: 'return=representation' },
    body: JSON.stringify(row),
  });
  if (!response.ok) {
    console.error(`Saving to ${table} failed:`, response.status, await response.text());
    return reply(500, { success: false, error: 'Could not save the submission' });
  }
  const [saved] = await response.json();
  return reply(200, { success: true, data: saved });
});
