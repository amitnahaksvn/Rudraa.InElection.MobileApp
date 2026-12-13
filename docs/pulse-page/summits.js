// Puts the Quad and ASEAN summits on the Pulse page. Run with summits.sh. Safe
// to run again. Their lines, pictures and dates come from
// ../major-events/events.json and only fill what a record does not have; the
// app takes the rest of each page from that file.
const file = JSON.parse(require('fs').readFileSync('../major-events/events.json', 'utf8'));
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
for (const [id, order] of [
  ['6ad2e0ab653ef764376ad1f6', 24], // Quad Leaders Summit 2026
  ['6af6144bd214ad89ff07481d', 25], // ASEAN Summit 2026
]) {
  const event = file.events.find((e) => e.incidentId === id);
  const found = feeds.Incidents.updateOne(
    { _id: ObjectId(id) },
    { $set: { IsPulseEnabled: true, EventStatus: 'Ended', EventOrder: order } });
  print(`${event.name}: matched ${found.matchedCount}, changed ${found.modifiedCount}`);
  if (!found.matchedCount) continue;
  feeds.IncidentDetails.updateOne({ _id: id }, { $setOnInsert: { Type: event.type } }, { upsert: true });
  const fields = {
    Type: event.type, Tagline: event.tagline, ImageUrl: event.imageUrl,
    ExpectedDate: event.expectedDate, ActualStartDate: event.actualStartDate,
    ActualEndDate: event.actualEndDate,
  };
  for (const [name, value] of Object.entries(fields)) {
    if (value) feeds.IncidentDetails.updateOne({ _id: id, [name]: { $in: [null, ''] } }, { $set: { [name]: value } });
  }
}
