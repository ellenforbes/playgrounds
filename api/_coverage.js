// The site covers the Hunter Region northwards. This leaves out everything south of Lake Macquarie
// (Central Coast, Sydney, ACT) and NSW west of the Upper Hunter (e.g. Forbes). Playgrounds and events
// outside it are hidden from the site but still in Supabase.
// The underscore in the file name stops Vercel from publishing this as a page of its own.
exports.inCoverageArea = ({ lat, lng }) => lat > -33.2 && (lat > -29 || lng > 149.7);
