// Shows, approves or rejects a playground submission, or an edit to a library or pool, for review.html. The code in the emailed
// link proves the request came from the review email (see signReview()).
//
// Request: { type, id, code } to view, plus action: 'approve' or 'reject' to finish the review.
// Deploy with "Verify JWT" off: the publishable key is checked in serveJson() instead.
import {
  adminClient, currentPoint, describeSubmission, isValidReview, playgroundFields, pointFrom, reply, type Row, serveJson, type SubmissionType, TYPES,
} from '../_shared/submissions.ts';
import { placePoint, PLACES } from '../_shared/places.ts';

type Client = ReturnType<typeof adminClient>;

/** Throws if a database or storage call failed. */
function check<T>(result: { data: T; error: unknown }): T {
  if (result.error) throw result.error;
  return result.data;
}

const photoPath = (submission: Row) => String(submission.photo ?? '').replace('PhotosStaging/', '');

async function publishPhoto(supabase: Client, path: string) {
  const photo = check(await supabase.storage.from('PhotosStaging').download(path))!;
  check(await supabase.storage.from('Photos').upload(path, photo, { contentType: photo.type, upsert: true }));
}

async function approveEdit(supabase: Client, edit: Row) {
  const { geom: _geom, lat: _lat, lng: _lng, photo: _photo, ...update } = playgroundFields(edit);
  const point = pointFrom(edit);
  if (photoPath(edit)) update.photo = photoPath(edit);
  if (point) Object.assign(update, { geom: `SRID=4326;POINT(${point.lng} ${point.lat})`, boundaries_updated: false });
  update.last_visit_date = edit.submitted_at;
  check(await supabase.from('playgrounds_main').update(update).eq('uid', edit.uid).select('uid').single());
  if (edit.no_cafe != null) {
    check(await supabase.from('playground_cafe_edits').upsert({
      uid: edit.uid,
      no_cafe: edit.no_cafe,
      name: edit.cafe_name,
      distance_m: edit.cafe_distance_m,
      updated_at: new Date().toISOString(),
    }));
  }
}

/** Takes a playground off the map, after saving a full copy in playgrounds_removed. */
async function approveRemoval(supabase: Client, { uid, remove_reason }: Row) {
  const details: Row | null = check(await supabase.from('playgrounds_main').select('*').eq('uid', uid).maybeSingle());
  if (!details) return;  // already gone
  check(await supabase.from('playgrounds_removed').upsert({
    uid, name: details.name, reason: remove_reason, details, removed_at: new Date().toISOString(),
  }));
  check(await supabase.from('playgrounds_main').delete().eq('uid', uid));
}

const placeTable = ({ kind }: Row) => PLACES[String(kind)].table;

async function approvePlaceEdit(supabase: Client, edit: Row) {
  const update: Row = { ...edit.changes as Row };
  if (edit.kind === 'pool') update.updated_at = new Date().toISOString();
  check(await supabase.from(placeTable(edit)).update(update).eq('id', edit.place_id).select('id').single());
}

/** Takes a library or pool off the map, after saving a full copy in places_removed. */
async function approvePlaceRemoval(supabase: Client, { kind, place_id, remove_reason }: Row) {
  const table = placeTable({ kind });
  const details: Row | null = check(await supabase.from(table).select('*').eq('id', place_id).maybeSingle());
  if (!details) return;  // already gone
  check(await supabase.from('places_removed').upsert({
    place_id, kind, name: details.name, reason: remove_reason, details, removed_at: new Date().toISOString(),
  }));
  check(await supabase.from(table).delete().eq('id', place_id));
}

async function approveNew(supabase: Client, playground: Row) {
  const { lat, lng, ...fields } = playgroundFields(playground);
  check(await supabase.from('playgrounds_main').insert({
    ...fields,
    photo: photoPath(playground) || null,
    geom: `SRID=4326;POINT(${lng} ${lat})`,
    last_visit_date: new Date().toISOString().split('T')[0],
    boundaries_updated: false,
  }).select('uid').single());
}

serveJson(async (body) => {
  const { type, code, action } = body;
  const id = String(body.id ?? '');
  if (typeof type !== 'string' || !Object.hasOwn(TYPES, type) || !(await isValidReview(type, id, code))) {
    return reply(403, { success: false, error: 'This review link is not valid.' });
  }
  if (action !== undefined && action !== 'approve' && action !== 'reject') {
    return reply(400, { success: false, error: 'Unknown action' });
  }

  const supabase = adminClient();
  const { table, key } = TYPES[type as SubmissionType];
  const submission: Row | null = check(await supabase.from(table).select('*').eq(key, id).maybeSingle());
  if (!submission) return reply(404, { success: false, error: 'This submission has already been reviewed.' });

  const path = photoPath(submission);
  if (!action) {
    const current = type === 'edit'
      ? check(await supabase.from('playgrounds_main').select('*').eq('uid', submission.uid).maybeSingle()) ?? {}
      : type === 'place'
      ? check(await supabase.from(placeTable(submission)).select('*').eq('id', submission.place_id).maybeSingle()) ?? {}
      : {};
    const moved = type === 'place' ? placePoint((submission.changes ?? {}) as Row) : submission;
    const photo = path ? await supabase.storage.from('PhotosStaging').createSignedUrl(path, 3600) : null;
    return reply(200, {
      success: true,
      name: submission.name,
      submittedBy: submission.submitted_by_email,
      submittedAt: submission.submitted_at,
      changes: await describeSubmission(supabase, submission, current),
      removal: Boolean(submission.remove_reason),
      kind: submission.kind ?? 'playground',
      lat: moved?.lat,
      lng: moved?.lng,
      currentLocation: type === 'place' ? placePoint(current) : currentPoint(current),
      photoUrl: photo?.data?.signedUrl,
    });
  }

  if (action === 'approve') {
    if (path) await publishPhoto(supabase, path);
    const approve = type === 'place' ? (submission.remove_reason ? approvePlaceRemoval : approvePlaceEdit)
      : submission.remove_reason ? approveRemoval : type === 'edit' ? approveEdit : approveNew;
    await approve(supabase, submission);
  }
  check(await supabase.from(`${table}_processed`).insert({
    ...submission,
    status: action === 'approve' ? 'accepted' : 'rejected',
    processed_at: new Date().toISOString(),
  }));
  check(await supabase.from(table).delete().eq(key, id));

  // Last, so that a failure above can be retried
  if (action === 'approve' && path) {
    const { error } = await supabase.storage.from('PhotosStaging').remove([path]);
    if (error) console.error('Could not delete the staging photo:', error);
  }
  return reply(200, { success: true });
});
