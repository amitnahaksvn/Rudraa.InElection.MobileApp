// Conflicts and IPL, plus clean-up across the pages (checked 14 Dec 2026). Run
// with pages.sh, after briefing.sh. Safe to run again: it replaces these lists
// and only adds to the hidden stories.
// Sources: the app's own stories; Al Jazeera (12 Dec) and CNBC (11 Dec) on the
// holiday ceasefire; CricketNews and CricketDream on the IPL auction.
const details = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds').IncidentDetails;
const on = (date, text) => ({ date, text });
const big = (icon, value, label) => ({ icon, value, label });
const fill = (name, id, part, hidden = []) => {
  const update = {};
  const set = {};
  for (const [key, value] of Object.entries(part)) set[`Details.${key}`] = value;
  if (Object.keys(set).length) update.$set = set;
  if (hidden.length) update.$addToSet = { 'Details.hidden': { $each: hidden } };
  const r = details.updateOne({ _id: id }, update);
  print(`${name}: matched ${r.matchedCount}, changed ${r.modifiedCount}`);
};

fill('Russia-Ukraine War', '6b102f207e30e98d3a82774f', {
  highlights: [
    big('handshake', 'Dec 31–Jan 2', 'New Year ceasefire'),
    big('handshake', 'Jan 6–8', 'Second ceasefire'),
    big('people', '3,404', 'Prisoners to be swapped'),
    big('calendar', 'Feb 2022', 'Full-scale war began'),
  ],
  moments: [
    on('6 Jan 2027', 'Second holiday ceasefire due, to 8 January'),
    on('31 Dec 2026', 'New Year ceasefire due, to 2 January'),
    on('15 Dec 2026', 'Prisoner exchange tentatively due, to 16 December'),
    on('11 Dec 2026', 'Russia and Ukraine agree two short holiday ceasefires'),
    on('10 Dec 2026', 'Putin says taking the rest of Donetsk is inevitable'),
    on('9 Dec 2026', 'Russia says its troops are near Zaporizhzhia'),
    on('6 Dec 2026', 'CIA chief: Putin has promised Ukraine will fall this winter'),
    on('2 Dec 2026', 'Rubio warns the war could spill into other countries'),
    on('Nov 2026', 'US-mediated talks held in Abu Dhabi'),
    on('Dec 2025', 'US and Russian envoys hold talks in Miami'),
    on('May 2025', 'Direct talks with Ukraine resume in Istanbul'),
    on('Aug 2024', 'Ukraine crosses into Russia’s Kursk region'),
    on('Nov 2022', 'Ukraine retakes Kherson city'),
    on('Sep 2022', 'Russia claims to annex four regions'),
    on('Feb 2022', 'Russia launches a full-scale invasion'),
  ],
});

fill('US-Iran Conflict', '6afb1b20dd6f0ff7c889e82e', {
  highlights: [
    big('calendar', 'Feb 28', 'War began, 2026'),
    big('doc', '7', 'Iran’s demands of the US'),
    big('globe', '2 days', 'To reopen Hormuz, Iran says'),
    big('flag', '30+', 'Ship attacks in October'),
  ],
  moments: [
    on('9 Dec 2026', 'Rubio says Iran cannot get its energy to market'),
    on('6 Dec 2026', 'Iran offers to reopen Hormuz if the US meets seven demands'),
    on('30 Nov 2026', 'US destroys an Iranian sea drone laying mines'),
    on('29 Nov 2026', 'Iran’s army chief says Hormuz stays closed'),
    on('27 Nov 2026', 'US disables a ship in the Gulf of Oman blockade'),
    on('22 Nov 2026', 'Ship attacks near Hormuz pass 30 in October'),
    on('17 Nov 2026', 'US strikes Iran’s Qeshm Island'),
    on('17 Nov 2026', 'Iran and Oman discuss shipping security in Muscat'),
    on('Sep 2026', 'Iran sets out a plan at the UN to reopen Hormuz'),
    on('Jul 2026', 'Blockade reinstated as attacks resume'),
    on('Jun 2026', 'Interim memorandum; US lifts its blockade'),
    on('Apr 2026', 'Ceasefire; Islamabad talks end without a deal'),
    on('28 Feb 2026', 'US and Israel strike Iran'),
  ],
}, ['6afd485119020ee7947db368' /* gets Blinken's post wrong */]);

fill('IPL 2027', '6af3eb589f13e75fcaf2771f', {
  highlights: [
    big('calendar', 'Dec 16', 'Mini-auction in Goa'),
    big('people', '66', 'Places to fill, 25 overseas'),
    big('coins', '₹47.45 cr', 'Largest purse, Lucknow'),
    big('star', '184', 'Players retained'),
  ],
  // No Teams block: its room goes to Key Moments.
  participants: [],
  agenda: [
    on('Nov 17, 2026', 'Retained and released lists announced'),
    on('Dec 15, 2026', 'Franchise owners meet the BCCI in Goa'),
    on('Dec 16, 2026', 'Player mini-auction in Goa'),
  ],
  moments: [
    on('13 Dec 2026', 'Mitchell Marsh pulls out of IPL 2027'),
    on('13 Dec 2026', 'Overseas earnings at the auction capped at ₹18 crore'),
    on('12 Dec 2026', 'Tie-breaker bid rules set for the Goa auction'),
    on('30 Nov 2026', 'Marco Jansen retires from the IPL'),
    on('24 Nov 2026', '1,220 players register for the auction'),
    on('17 Nov 2026', 'Teams name retained and released players'),
    on('17 Nov 2026', 'MS Dhoni retires from the IPL'),
    on('11 Nov 2026', 'Hardik Pandya moves to Punjab Kings in an ₹18 crore trade'),
  ],
}, ['6b1d914ecb00e2ed69317f7f' /* a PSL signing */]);

fill('Winter Session', '6b12caa9475729c1404c91af', {
  highlights: [
    big('calendar', 'Dec 21–30', 'Session dates'),
    big('institution', '7', 'Expected sitting days'),
    big('doc', '12', 'Bills passed last session'),
  ],
});

fill('Trade deal stories', '6ad6119c451965f7aeefad29', {}, ['6ada2806e64f5af4072e0f80' /* an interview preview */]);
fill('Kumbh stories', '6ac4f0485b4ee61143c80f51', {}, ['6adf3077bf5f82131752778e' /* caged monkeys */]);
fill('Canada stories', '6ae460509a48d062ece80ff6', {}, ['6b1d8ef1cb00e2ed69317f31' /* about the US */]);
