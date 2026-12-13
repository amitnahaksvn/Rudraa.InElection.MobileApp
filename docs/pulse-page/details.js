// Names, templates (Type) and page details of the Pulse events. Run with
// details.sh. Names and types are set; a detail already recorded is left alone.
// Facts are from ../major-events/events.json, the news feed and press reports
// as of 13 Dec 2026.
const file = JSON.parse(require('fs').readFileSync('../major-events/events.json', 'utf8'));
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
let changed = 0;

for (const [id, name] of [
  ['6ad6119c451965f7aeefad29', 'India-US Trade Deal'],
  ['6b19fa33bf2847f49e6cd900', 'PM Modi’s Four-Nation Visit 2026'],
  ['6ae460509a48d062ece80ff6', 'PM Modi’s Canada Visit 2026'],
  ['6ac4f0485b4ee61143c80f51', 'Nashik Kumbh Mela 2027'],
  ['6ad5629b451965f7aeefa375', 'Sabarimala Season 2026'],
  ['6afb1b20dd6f0ff7c889e82e', 'US-Iran Conflict'],
]) changed += feeds.Incidents.updateOne({ _id: ObjectId(id) }, { $set: { Name: name } }).modifiedCount;

for (const [id, type] of [
  ['6ac8cebb305328a0b61ba0e3', 'Briefing'], // Census
  ['6ad6119c451965f7aeefad29', 'Briefing'], // trade deal
  ['6af3eb589f13e75fcaf2771f', 'Sports'], // IPL
]) changed += feeds.IncidentDetails.updateOne({ _id: id }, { $set: { Type: type } }).modifiedCount;

const h = (icon, value, label) => ({ icon, value, label });
const on = (date, text) => ({ date, text });
const c = (name, flag) => ({ name, flag });
const stored = (id) => {
  const d = file.events.find((e) => e.incidentId === id).details;
  return { category: d.category, venue: d.venue, highlights: d.highlights };
};

const details = {
  '6afb6744dd6f0ff7c88a096c': { ...stored('6afb6744dd6f0ff7c88a096c'),
    about: 'Leaders of the G20 meet in Miami under the US presidency. Prime Minister Modi attends at the invitation of President Trump.' },
  '6aa2fc973971ee1e4727f659': { ...stored('6aa2fc973971ee1e4727f659'),
    about: 'India hosted the 18th BRICS summit in New Delhi, which adopted the New Delhi Declaration.',
    participants: [c('Brazil', '🇧🇷'), c('Russia', '🇷🇺'), c('India', '🇮🇳'), c('China', '🇨🇳'), c('S. Africa', '🇿🇦')] },
  '6b19fa33bf2847f49e6cd900': { ...stored('6b19fa33bf2847f49e6cd900'),
    agenda: [on('Dec 10–17', 'Four-nation tour'), on('Dec 11–12', 'Canada: Toronto and Ottawa'), on('Dec 13–15', 'USA: G20 Summit in Miami')],
    participants: [c('Czechia', '🇨🇿'), c('Canada', '🇨🇦'), c('USA', '🇺🇸'), c('Belgium', '🇧🇪')] },
  '6ae460509a48d062ece80ff6': {
    category: 'Tour', venue: 'Toronto and Ottawa',
    about: 'The first bilateral visit to Canada by an Indian Prime Minister since 2015, with trade, AI, defence and energy on the agenda.',
    agenda: [on('Dec 11', 'Toronto: diaspora event'), on('Dec 12', 'Ottawa: talks with Prime Minister Carney')],
    participants: [c('India', '🇮🇳'), c('Canada', '🇨🇦')] },
  '6afa8117dd6f0ff7c8899427': {
    category: 'Union Budget',
    about: 'The Centre presents its accounts and tax proposals for 2027-28 in Parliament.' },
  '6ac8cebb305328a0b61ba0e3': {
    category: 'Census',
    about: 'The national count of India’s population and households.' },
  '6ad6119c451965f7aeefad29': {
    category: 'Trade Deal',
    about: 'India and the United States are in the final stage of negotiating a trade agreement.' },
  '6af3eb589f13e75fcaf2771f': {
    category: 'Cricket',
    about: 'The 2027 season of the Indian Premier League. The fixtures are not announced yet.',
    highlights: [h('people', '10', 'Teams')],
    participants: ['Chennai Super Kings', 'Delhi Capitals', 'Gujarat Titans', 'Kolkata Knight Riders', 'Lucknow Super Giants',
      'Mumbai Indians', 'Punjab Kings', 'Rajasthan Royals', 'Royal Challengers Bengaluru', 'Sunrisers Hyderabad'].map((name) => ({ name })) },
  '6ac4f0485b4ee61143c80f51': {
    category: 'Kumbh Mela', venue: 'Nashik and Trimbakeshwar',
    highlights: [h('calendar', '12 years', 'Between Kumbhs'), h('star', '3', 'Main bathing days'), h('people', '40,000', 'Police planned')],
    agenda: [on('Oct 31, 2026', 'Flag hoisting opens the Kumbh'), on('Aug 2, 2027', 'First Amrit Snan'),
      on('Aug 31, 2027', 'Second Amrit Snan'), on('Sep 11, 2027', 'Third Amrit Snan'), on('Jul 24, 2028', 'Kumbh closes')] },
  '6ad5629b451965f7aeefa375': {
    category: 'Pilgrimage', venue: 'Sabarimala, Kerala',
    highlights: [h('calendar', 'Nov–Jan', 'Season'), h('people', '90,000', 'Daily darshan')],
    agenda: [on('Nov 16, 2026', 'Temple opens for the season'), on('Dec 27, 2026', 'Mandala Pooja'),
      on('Dec 30, 2026', 'Reopens for Makaravilakku'), on('Jan 14, 2027', 'Makaravilakku'), on('Jan 20, 2027', 'Season closes')] },
  '6b01e0786e6b73dd07a6cf03': {
    category: 'Magh Mela', venue: 'Sangam, Prayagraj',
    about: 'Bathing dates follow the Hindu calendar. The official schedule is not published yet.',
    highlights: [h('institution', '35', 'Ghats'), h('flag', '9', 'Pontoon bridges'), h('coins', '₹200 Cr', 'Budget')],
    agenda: [on('Jan 15, 2027', 'Makar Sankranti'), on('Jan 22, 2027', 'Paush Purnima'), on('Feb 6, 2027', 'Mauni Amavasya'),
      on('Feb 11, 2027', 'Basant Panchami'), on('Feb 20, 2027', 'Maghi Purnima'), on('Mar 6, 2027', 'Maha Shivratri')] },
  '6b102f207e30e98d3a82774f': {
    category: 'Armed Conflict',
    about: 'Russia’s full-scale invasion of Ukraine began in February 2022. The war and efforts to end it continue.',
    agenda: [on('Feb 2022', 'Russia launches a full-scale invasion'), on('Sep 2022', 'Russia claims to annex four regions'),
      on('Nov 2022', 'Ukraine retakes Kherson city'), on('Aug 2024', 'Ukraine crosses into Russia’s Kursk region')],
    participants: [c('Russia', '🇷🇺'), c('Ukraine', '🇺🇦')] },
  '6afb1b20dd6f0ff7c889e82e': {
    category: 'Armed Conflict',
    about: 'The conflict that began with US and Israeli strikes on Iran has disrupted shipping through the Strait of Hormuz.',
    agenda: [on('Feb 28, 2026', 'US and Israel strike Iran'), on('Apr 2026', 'Ceasefire; Islamabad talks end without a deal'),
      on('Apr 2026', 'US blockade of Iranian ports begins'), on('Jul 2026', 'Blockade reinstated as attacks resume')],
    participants: [c('USA', '🇺🇸'), c('Israel', '🇮🇱'), c('Iran', '🇮🇷')] },
};
// The winter session, by its type: there is one marked.
const session = feeds.IncidentDetails.findOne({ Type: 'ParliamentSession' }, { _id: 1 });
if (session) details[session._id] = { category: 'Parliament Session', venue: 'New Delhi',
  about: 'Parliament’s winter session, with the government’s bills and the Opposition’s issues before both Houses.' };

for (const [id, fields] of Object.entries(details)) {
  feeds.IncidentDetails.updateOne({ _id: id }, { $setOnInsert: { Details: {} } }, { upsert: true });
  for (const [key, value] of Object.entries(fields)) {
    if (value === undefined) continue;
    changed += feeds.IncidentDetails.updateOne(
      { _id: id, [`Details.${key}`]: null }, { $set: { [`Details.${key}`]: value } }).modifiedCount;
  }
}
print(`fields changed: ${changed}`);
