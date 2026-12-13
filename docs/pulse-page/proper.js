// Puts the Pulse pages in order: the war timelines brought up to date, Key
// Moments for BRICS, and stories that do not belong on a page hidden from it.
// Run with proper.sh. Hiding changes only the page's record, never the stories:
// remove Details.hidden to show them again.
const details = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds').IncidentDetails;
const on = (date, text) => ({ date, text });
const set = (id, field, value) => {
  const r = details.updateOne({ _id: id }, { $set: { [field]: value } });
  print(`${id} ${field}: matched ${r.matchedCount}, changed ${r.modifiedCount}`);
};

set('6b102f207e30e98d3a82774f', 'Details.agenda', [ // Russia-Ukraine
  on('Feb 2022', 'Russia launches a full-scale invasion'),
  on('Sep 2022', 'Russia claims to annex four regions'),
  on('Nov 2022', 'Ukraine retakes Kherson city'),
  on('Aug 2024', 'Ukraine crosses into Russia’s Kursk region'),
  on('May 2025', 'Direct talks with Ukraine resume in Istanbul'),
  on('Dec 2025', 'US and Russian envoys hold talks in Miami'),
  on('Nov 2026', 'US-mediated talks in Abu Dhabi end without a breakthrough'),
]);
set('6afb1b20dd6f0ff7c889e82e', 'Details.agenda', [ // US-Iran
  on('Feb 28, 2026', 'US and Israel strike Iran'),
  on('Apr 2026', 'Ceasefire; Islamabad talks end without a deal'),
  on('Apr 2026', 'US blockade of Iranian ports begins'),
  on('Jun 2026', 'Interim memorandum; US lifts its blockade'),
  on('Jul 2026', 'Blockade reinstated as attacks resume'),
  on('Sep 2026', 'Iran sets out a plan at the UN to reopen Hormuz'),
  on('Dec 2026', 'Iran offers reopening in two days if the US meets demands'),
]);
set('6aa2fc973971ee1e4727f659', 'Details.moments', [ // BRICS
  on('22 Nov 2026', 'Om Birla attends the BRICS Women Leadership Summit in Jaipur'),
  on('28 Oct 2026', 'BRICS Parliamentary Forum adopts a joint declaration'),
  on('27 Oct 2026', 'Forum condemns the 2025 Pahalgam terror attack'),
  on('24 Oct 2026', 'Modi and Putin target $100 billion trade by 2030'),
  on('14 Oct 2026', 'Sheikh Hasina criticises Bangladesh for skipping the summit'),
  on('13 Sep 2026', 'PM Modi pauses his summit speech for Xi Jinping'),
]);

set('6b12caa9475729c1404c91af', 'Details.hidden', // Parliament session
  ['6b16aa58c655ff0d777bbb79', '6b156369c655ff0d777bab17']);
set('6ac8cebb305328a0b61ba0e3', 'Details.hidden', // Census: the farm census
  ['6b192d754d16296c900fe7a0']);
set('6ac4f0485b4ee61143c80f51', 'Details.hidden', // Nashik: Haridwar's Kumbh
  ['6b017d426a23b58836cba4d7', '6afc4683232bc4e95d3d8a09']);
set('6aa2fc973971ee1e4727f659', 'Details.hidden', // BRICS
  ['6afbc2fe19020ee7947d7c9b', '6afe9290232bc4e95d3ddb87', '6afc51f819020ee7947d9342',
    '6ae5707dd44e3eb94d394810', '6aa694d77d5a6fb4b6e8aa1c']);
