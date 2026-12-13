// Puts the BRICS summit and the PM's visit on the Pulse page. Run with enable.sh.
// Safe to run again. Pictures and dates are taken from
// ../major-events/events.json and only fill what a record does not have.
const file = JSON.parse(require('fs').readFileSync('../major-events/events.json', 'utf8'));
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
for (const [id, order] of [
  ['6b19fa33bf2847f49e6cd900', 11], // PM Modi's four-nation visit (ongoing)
  ['6aa2fc973971ee1e4727f659', 22], // BRICS Summit (ended)
]) {
  const event = file.events.find((e) => e.incidentId === id);
  const status = event.status === 'Completed' ? 'Ended' : event.status;
  printjson(feeds.Incidents.updateOne(
    { _id: ObjectId(id) },
    { $set: { IsPulseEnabled: true, EventStatus: status, EventOrder: order } }));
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

// Tentative dates for events that have none, marked so the app says so. Press
// reports as of 13 Dec 2026, not official: correct them when announced.
for (const [id, month] of [
  ['6ac8cebb305328a0b61ba0e3', '2027-02'], // Census: population count
  ['6af3eb589f13e75fcaf2771f', '2027-03'], // IPL 2027 start
  ['6ad6119c451965f7aeefad29', '2026-12'], // India-US trade deal signing
]) {
  feeds.IncidentDetails.updateOne({ _id: id }, { $setOnInsert: { Details: {} } }, { upsert: true });
  printjson(feeds.IncidentDetails.updateOne(
    { _id: id, ExpectedDate: { $in: [null, ''] }, ActualStartDate: { $in: [null, ''] } },
    { $set: { ExpectedDate: month, 'Details.tentative': true } }));
}

// Dates for events that are not on the Pulse page yet, so they are ready if
// switched on. This does not switch any on. Only fills records with no date.
for (const [id, fields] of [
  // Announced: World Cup, Nashik Kumbh, Sabarimala season, Nagpur session, chess.
  ['6b16b5c0b241b2a8757ebb4f', { ActualStartDate: '2027-10-02', ActualEndDate: '2027-11-21' }],
  ['6ac4f0485b4ee61143c80f51', { ActualStartDate: '2026-10-31', ActualEndDate: '2028-07-24' }],
  ['6ad5629b451965f7aeefa375', { ActualStartDate: '2026-11-16', ActualEndDate: '2027-01-20' }],
  ['6b16a60eb241b2a8757eb531', { ActualStartDate: '2026-12-07', ActualEndDate: '2026-12-18' }],
  ['6af377289968093243bf5c98', { ActualStartDate: '2026-11-22', ActualEndDate: '2026-12-13' }],
  // Tentative: not officially scheduled.
  ['6b01e0786e6b73dd07a6cf03', { ExpectedDate: '2027-01-15', 'Details.tentative': true }], // Magh Mela
  ['6ad58f9f451965f7aeefa58e', { ExpectedDate: '2028-05', 'Details.tentative': true }], // Karnataka
  ['6b1d6e8eee53475afbe91589', { ExpectedDate: '2028-11', 'Details.tentative': true }], // Rajasthan
  ['6b1a5f01bf2847f49e6d0091', { ExpectedDate: '2029-04', 'Details.tentative': true }], // Lok Sabha
]) {
  feeds.IncidentDetails.updateOne({ _id: id }, { $setOnInsert: { Details: {} } }, { upsert: true });
  printjson(feeds.IncidentDetails.updateOne(
    { _id: id, ExpectedDate: { $in: [null, ''] }, ActualStartDate: { $in: [null, ''] } },
    { $set: fields }));
}

// Switches on the Kumbh, Sabarimala, the Canada visit, the Magh Mela and the
// two wars. Their pictures are in incidents/, put up by upload.sh. The wars get
// no start date: the server reads a start with no end as a single day.
const images = 'https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/public/images/IncidentImage/';
for (const [id, order, status, type, tagline, dates] of [
  ['6ac4f0485b4ee61143c80f51', 12, 'Ongoing', 'Festival', 'Simhastha Kumbh at Nashik and Trimbakeshwar', {}],
  ['6ad5629b451965f7aeefa375', 13, 'Ongoing', 'Festival', 'Mandala-Makaravilakku pilgrimage season', {}],
  ['6b102f207e30e98d3a82774f', 14, 'Ongoing', 'Conflict', 'The war, peace talks and what follows', {}],
  ['6afb1b20dd6f0ff7c889e82e', 15, 'Ongoing', 'Conflict', 'The conflict and shipping through Hormuz', {}],
  ['6b01e0786e6b73dd07a6cf03', 16, 'Upcoming', 'Festival', 'Holy bathing days at the Sangam, Prayagraj', {}],
  ['6ae460509a48d062ece80ff6', 23, 'Ended', 'Tour', 'PM Modi in Toronto and Ottawa', { ActualStartDate: '2026-12-11', ActualEndDate: '2026-12-12' }],
]) {
  printjson(feeds.Incidents.updateOne(
    { _id: ObjectId(id) },
    { $set: { IsPulseEnabled: true, EventStatus: status, EventOrder: order } }));
  feeds.IncidentDetails.updateOne({ _id: id }, { $setOnInsert: { Type: type } }, { upsert: true });
  const fields = { Type: type, Tagline: tagline, ImageUrl: `${images}${id}.jpg`, ...dates };
  for (const [name, value] of Object.entries(fields)) {
    feeds.IncidentDetails.updateOne({ _id: id, [name]: { $in: [null, ''] } }, { $set: { [name]: value } });
  }
}
