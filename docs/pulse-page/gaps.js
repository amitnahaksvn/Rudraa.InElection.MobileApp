// Fills what the trade deal, IPL and census pages lacked. Run with gaps.sh.
// Every line comes from the incident's own stories as of 13 Dec 2026. A line
// under the title, dates and moments already recorded are left alone.
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
const details = feeds.IncidentDetails;
const on = (date, text) => ({ date, text });
let changed = 0;

const missing = (id, field, value) =>
  details.updateOne({ _id: id, [field]: null }, { $set: { [field]: value } }).modifiedCount;

const trade = '6ad6119c451965f7aeefad29';
changed += missing(trade, 'Tagline', 'Close to done, but no announcement due at the G20');
changed += missing(trade, 'Details.moments', [
  on('11 Dec 2026', 'Amitabh Kant urges India to negotiate in the national interest'),
  on('10 Dec 2026', 'Rubio: no trade deal announcement due at the G20'),
  on('8 Dec 2026', 'Samyukt Kisan Morcha calls protests against the proposed deal'),
  on('3 Dec 2026', 'GTRI: deal would cut the extra US tariff from 25% to 17%'),
  on('27 Nov 2026', 'Piyush Goyal says the agreement is close to completion'),
  on('14 Nov 2026', 'Jaishankar: bulk of the issues have been sorted out'),
  on('22 Oct 2026', 'Jaishankar: talks in final stage, last-mile issues remain'),
  on('19 Oct 2026', 'Rubio says the two countries are very close to a deal'),
]);

const ipl = '6af3eb589f13e75fcaf2771f';
changed += missing(ipl, 'Tagline', 'Ten teams rebuild at the Goa mini-auction');
changed += missing(ipl, 'Details.agenda', [on('Dec 16, 2026', 'Player mini-auction in Goa')]);
changed += details.updateOne({ _id: ipl }, { $set: { 'Details.about':
  'The 2027 season of the Indian Premier League. The player auction is on 16 December in Goa; the fixtures are not announced yet.' } }).modifiedCount;

const census = '6ac8cebb305328a0b61ba0e3';
changed += missing(census, 'Tagline', 'The population count, with caste enumeration, is under way');
changed += missing(census, 'Details.agenda', [
  on('Nov 16, 2026', 'Self-enumeration opens in poll-bound states'),
  on('Dec 1, 2026', 'Population enumeration begins in 4 states'),
  on('Jan 10, 2027', 'Self-enumeration opens for the second phase (to Jan 24)'),
  on('Jan 25, 2027', 'Second-phase enumeration (to Feb 28)'),
  on('Mar 1, 2027', 'Reference date; revision round to Mar 5'),
]);
changed += missing(census, 'Details.moments', [
  on('1 Dec 2026', 'Field operations for population enumeration begin in 4 states'),
  on('26 Nov 2026', 'Supreme Court asks Centre for caste census procedures'),
  on('18 Nov 2026', 'Census portal drops over 200 “other religion” entries'),
  on('16 Nov 2026', 'Second phase begins in Uttar Pradesh and other poll-bound states'),
  on('9 Nov 2026', 'Manipur High Court pauses the census there until April 2027'),
]);

print(`changed: ${changed}`);
