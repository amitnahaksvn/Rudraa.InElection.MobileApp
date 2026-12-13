// The Pulse page's record, and pictures for the events that have none.
// Run with seed.sh. Safe to run again.
const page = JSON.parse(require('fs').readFileSync('page.json', 'utf8'));
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
printjson(feeds.PulsePage.replaceOne({ _id: 'page' }, page, { upsert: true }));
// Records each event's stored picture. One already set is left alone.
const stored = 'https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/public/images/IncidentImage';
for (const id of [
  '6afa8117dd6f0ff7c8899427', // Union Budget 2027
  '6afb6744dd6f0ff7c88a096c', // G20 Summit 2026
  '6ac8cebb305328a0b61ba0e3', // Census 2027
  '6af3eb589f13e75fcaf2771f', // IPL 2027
  '6ad6119c451965f7aeefad29', // India-US trade deal
]) {
  printjson(feeds.IncidentDetails.updateOne(
    { _id: id, ImageUrl: { $in: [null, ''] } }, { $set: { ImageUrl: `${stored}/${id}.jpg` } }));
}
