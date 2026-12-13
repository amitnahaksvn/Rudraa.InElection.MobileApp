// The order of the Pulse page: what is ongoing, then the state elections, then
// what is coming, then what has ended (14 Dec 2026). Run with order.sh.
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
for (const [id, order] of [
  ['6afb6744dd6f0ff7c88a096c', 0], // G20 Summit 2026
  ['6ac8cebb305328a0b61ba0e3', 1], // Census 2027
  ['6ad6119c451965f7aeefad29', 2], // India-US Trade Deal
  ['6b19fa33bf2847f49e6cd900', 3], // PM Modi’s Four-Nation Visit 2026
  ['6ac4f0485b4ee61143c80f51', 4], // Nashik Kumbh Mela 2027
  ['6ad5629b451965f7aeefa375', 5], // Sabarimala Season 2026
  ['6b102f207e30e98d3a82774f', 6], // Russia-Ukraine War
  ['6afb1b20dd6f0ff7c889e82e', 7], // US-Iran Conflict
  ['6aa6ab90ae38b6b1a37bce07', 8], // Uttar Pradesh Assembly Election 2027
  ['6aa815e8e729634f9fcb754a', 9], // Punjab Assembly Election 2027
  ['6aa7a8dee729634f9fcb6d11', 10], // Uttarakhand Assembly Election 2027
  ['6ad4fdab5e10090d3c6db8ae', 11], // Manipur Assembly Election 2027
  ['6a9ffc57066dccc65fc97baf', 12], // Goa Assembly Election 2027
  ['6b12caa9475729c1404c91af', 13], // Parliament Winter Session 2026
  ['6afa8117dd6f0ff7c8899427', 14], // Union Budget 2027
  ['6af3eb589f13e75fcaf2771f', 15], // IPL 2027
  ['6b01e0786e6b73dd07a6cf03', 16], // Magh Mela 2027
  ['6aa2fc973971ee1e4727f659', 17], // BRICS Summit 2026
  ['6ae460509a48d062ece80ff6', 18], // PM Modi’s Canada Visit 2026
]) {
  let r;
  // Cosmos turns requests away when it is busy; wait and ask again.
  for (let attempt = 1; ; attempt++) {
    try {
      r = feeds.Incidents.updateOne({ _id: ObjectId(id) }, { $set: { EventOrder: order } });
      break;
    } catch (e) {
      if (e.code !== 16500 || attempt === 10) throw e;
      sleep(1000 * attempt);
    }
  }
  print(`${order}: matched ${r.matchedCount}, changed ${r.modifiedCount}`);
}
