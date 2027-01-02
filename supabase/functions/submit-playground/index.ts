// Saves a playground submission or edit from the website (postToEdgeFunction() in script.js) for
// review, adding the sender's IP address, then emails a link to review.html.
//
// Deploy with "Verify JWT" off: the publishable key is checked in serveJson() instead.
import {
  adminClient, cafeFields, type Change, describeSubmission, pointFrom, reply, type Row, serveJson, signReview, type SubmissionType, TYPES,
} from '../_shared/submissions.ts';

const SITE = 'https://playgrounds-iota.vercel.app';
const EMAIL_FROM = 'onboarding@resend.dev';
const EMAIL_TO = 'ellenmarieforbes@gmail.com';

const escapeHtml = (value: unknown) =>
  String(value ?? '').replace(/[&<>"']/g, (character) => `&#${character.charCodeAt(0)};`);

async function sendReviewEmail(type: SubmissionType, id: string, submission: Row, changes: Change[]) {
  const name = submission.name || 'Unnamed playground';
  const heading = submission.remove_reason ? 'Remove playground' : type === 'new' ? 'New playground' : 'Playground edit';
  const link = `${SITE}/review.html#type=${type}&id=${encodeURIComponent(id)}&code=${await signReview(type, id)}`;
  const cell = 'style="border: 1px solid #ddd; padding: 8px; text-align: left;"';
  const rows = changes.map(({ label, before, after }) => `<tr><th ${cell}>${escapeHtml(label)}</th>${
    type === 'edit' ? `<td ${cell}>${escapeHtml(before)}</td>` : ''}<td ${cell}>${escapeHtml(after)}</td></tr>`);

  const response = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { Authorization: `Bearer ${Deno.env.get('RESEND_API_KEY')}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      from: EMAIL_FROM,
      to: EMAIL_TO,
      subject: `${heading}: ${name}`,
      html: `<div style="font-family: system-ui, sans-serif; max-width: 600px; margin: 0 auto;">
        <h2>${heading}: ${escapeHtml(name)}</h2>
        <p>Submitted by ${escapeHtml(submission.submitted_by_email)}</p>
        <p><a href="${escapeHtml(link)}" style="display: inline-block; background: #542a7b; color: white;
          padding: 12px 24px; text-decoration: none; border-radius: 6px;">Review, then approve or reject</a></p>
        <table style="border-collapse: collapse; width: 100%;">${rows.join('') || '<tr><td>No changes found</td></tr>'}</table>
      </div>`,
    }),
  });
  if (!response.ok) throw new Error(`Resend: ${response.status} ${await response.text()}`);
}

serveJson(async ({ table, data }, req) => {
  const type = (Object.keys(TYPES) as SubmissionType[]).find((name) => TYPES[name].table === table);
  if (!type || !data || typeof data !== 'object' || Array.isArray(data)) {
    return reply(400, { success: false, error: 'Invalid submission' });
  }
  const supabase = adminClient();

  // Set here, or by the database, so they can't be chosen by the sender
  const {
    id: _id, uid, created_at: _createdAt, geom: _geom, no_cafe: _none, cafe_name: _cafe, cafe_distance_m: _metres,
    remove_reason, ...fields
  } = data as Row;
  const reason = type === 'edit' && typeof remove_reason === 'string' ? remove_reason.trim().slice(0, 1000) : '';
  if (remove_reason != null && !reason) return reply(400, { success: false, error: 'Please say why it should be removed' });
  const row: Row = {
    ...(reason ? { submitted_by_email: fields.submitted_by_email } : fields),
    status: 'pending',
    submitted_at: new Date().toISOString(),
    submitted_from_ip: req.headers.get('x-forwarded-for')?.split(',')[0].trim() || null,
  };

  let current: Row = {};
  if (type === 'edit') {
    const { data: playground, error } = await supabase.from('playgrounds_main').select('*').eq('uid', uid).maybeSingle();
    if (error || !playground) return reply(400, { success: false, error: 'Playground not found' });
    current = playground;
    row.uid = uid;
    delete row.lat;
    delete row.lng;
    const { lat, lng } = data as Row;
    const point = pointFrom({ lat, lng });
    if (!reason && (lat != null || lng != null) && !point) {
      return reply(400, { success: false, error: 'The new location must be in Australia' });
    }
    Object.assign(row, reason ? { name: playground.name, remove_reason: reason } : { ...cafeFields(data as Row), ...point });
    if (!(await describeSubmission(supabase, row, current)).length) {
      return reply(400, { success: false, error: 'Nothing has been changed' });
    }
  }

  const { data: saved, error } = await supabase.from(TYPES[type].table).insert(row).select().single();
  if (error) {
    console.error(`Saving to ${table} failed:`, error);
    return reply(500, { success: false, error: 'Could not save the submission' });
  }

  // The submission is safely saved by now, so an email problem is only logged
  try {
    await sendReviewEmail(type, String(saved[TYPES[type].key]), saved, await describeSubmission(supabase, saved, current));
  } catch (error) {
    console.error('Saved, but the review email failed:', error);
  }
  return reply(200, { success: true });
});
