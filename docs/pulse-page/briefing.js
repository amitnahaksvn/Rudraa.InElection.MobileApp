// Fills the four briefing pages (checked 14 Dec 2026): highlights, focus areas,
// about, key dates and key moments. Run with briefing.sh. Safe to run again:
// it replaces these lists and only adds to the hidden stories.
// Sources: the app's own stories; Cabinet approval of Census 2027 (12 Dec
// 2025); Union Budget 2026-27; IBEF's India-US trade figures for 2025-26;
// reports on the FCRA Bill committee.
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
const on = (date, text) => ({ date, text });
const big = (icon, value, label) => ({ icon, value, label });
const area = (icon, label) => ({ icon, label });
const show = (name, r) => print(`${name}: matched ${r.matchedCount}, changed ${r.modifiedCount}`);

// `record` holds fields of the IncidentDetails record itself, `details` of its
// Details part.
const fill = (name, id, details, hidden, record = {}) => {
  const set = { ...record };
  for (const [key, value] of Object.entries(details)) set[`Details.${key}`] = value;
  const update = { $set: set };
  if (hidden.length) update.$addToSet = { 'Details.hidden': { $each: hidden } };
  show(name, feeds.IncidentDetails.updateOne({ _id: id }, update));
};

// Census: enumeration has started.
show('Census status', feeds.Incidents.updateOne(
  { _id: ObjectId('6ac8cebb305328a0b61ba0e3') }, { $set: { EventStatus: 'Ongoing' } }));
fill('Census', '6ac8cebb305328a0b61ba0e3', {
  about: 'India’s 16th Census, and its first fully digital one. It counts every household and person, and records caste. House listing ran from April to September 2026; the population count is now under way.',
  highlights: [
    big('coins', '₹11,718 cr', 'Cost approved by the Cabinet'),
    big('people', '30 lakh', 'Field staff, including enumerators'),
    big('globe', '16', 'Languages for self-enumeration'),
    big('calendar', 'Mar 1, 2027', 'Reference date for the count'),
  ],
  focus: [
    area('people', 'Caste enumeration'),
    area('globe', 'Digital collection on mobile apps'),
    area('doc', 'Online self-enumeration'),
    area('target', 'Full coverage and data quality'),
  ],
  agenda: [
    on('Dec 1, 2026', 'House-to-house count begins in 4 states'),
    on('Jan 10, 2027', 'Self-enumeration opens for the second phase (to Jan 24)'),
    on('Jan 25, 2027', 'Delhi’s house-to-house count begins (to Feb 28)'),
    on('Feb 9, 2027', 'Main population enumeration (to Feb 28)'),
    on('Mar 1, 2027', 'Reference date; revision round to Mar 5'),
  ],
  // The dates ahead lead: the app lists these in place of the key dates.
  moments: [
    on('1 Mar 2027', 'Reference date for the count; revision round to 5 March'),
    on('9 Feb 2027', 'Main population enumeration runs to 28 February'),
    on('25 Jan 2027', 'Delhi’s house-to-house count begins, to 28 February'),
    on('10 Jan 2027', 'Self-enumeration opens for the second phase, to 24 January'),
    on('13 Dec 2026', 'Supreme Court to hear a plea on avoiding caste errors'),
    on('1 Dec 2026', 'Field operations for population enumeration begin in 4 states'),
    on('28 Nov 2026', 'Delhi’s second phase set for 25 January to 28 February'),
    on('26 Nov 2026', 'Supreme Court asks Centre for caste census procedures'),
    on('18 Nov 2026', 'Census portal drops over 200 “other religion” entries'),
    on('16 Nov 2026', 'Second phase begins in Uttar Pradesh and other poll-bound states'),
    on('10 Nov 2026', 'Second-phase enumeration set for 25 January to 28 February'),
    on('9 Nov 2026', 'Manipur High Court pauses the census there until April 2027'),
    on('31 Oct 2026', 'Jammu and Kashmir and Ladakh complete their fieldwork'),
    on('28 Oct 2026', 'Supreme Court declines a plea for a preset OBC caste list'),
    on('16 Oct 2026', 'Census rules amended to add private school teachers as enumerators'),
    on('17 Aug 2026', 'Self-enumeration opens in snow-bound areas'),
    on('1 Apr 2026', 'House listing begins'),
    on('12 Dec 2025', 'Cabinet approves ₹11,718 crore for Census 2027'),
    on('30 Apr 2025', 'Cabinet committee decides to include caste'),
  ],
}, ['6b192d754d16296c900fe7a0' /* the Agriculture Census */]);

fill('Trade deal', '6ad6119c451965f7aeefad29', {
  about: 'India and the United States are negotiating a bilateral trade agreement. They agreed a framework for an interim deal in February 2026, and officials now say only a few issues remain.',
  highlights: [
    big('target', '$500 bn', 'Trade target for 2030'),
    big('handshake', '$140.8 bn', 'Two-way goods trade, 2025-26'),
    big('growth', '$87.3 bn', 'India’s exports to the US, 2025-26'),
    big('coins', '$33.8 bn', 'India’s trade surplus, 2025-26'),
  ],
  focus: [
    area('coins', 'Tariffs on Indian goods'),
    area('leaf', 'Protecting farm interests'),
    area('infra', 'Textiles and other exports'),
    area('globe', 'Buying US energy, aircraft and technology'),
  ],
  agenda: [
    on('Dec 14, 2026', 'G20 in Miami (to Dec 15): Modi due to meet Trump; no deal announcement'),
  ],
  moments: [
    on('14 Dec 2026', 'G20 opens in Miami: Modi due to meet Trump, no deal announcement'),
    on('13 Dec 2026', 'Goyal says trade talks are under way ahead of Modi’s Miami visit'),
    on('11 Dec 2026', 'Amitabh Kant urges India to negotiate in the national interest'),
    on('10 Dec 2026', 'Rubio: no trade deal announcement due at the G20'),
    on('8 Dec 2026', 'Samyukt Kisan Morcha calls protests against the proposed deal'),
    on('3 Dec 2026', 'GTRI: deal would cut the extra US tariff from 25% to 17%'),
    on('27 Nov 2026', 'Piyush Goyal says the agreement is close to completion'),
    on('14 Nov 2026', 'Jaishankar: bulk of the issues have been sorted out'),
    on('29 Oct 2026', 'Goyal: farm interests will not be compromised'),
    on('22 Oct 2026', 'Jaishankar: talks in final stage, last-mile issues remain'),
    on('20 Oct 2026', 'US-India Business Council chief is optimistic about a deal'),
    on('19 Oct 2026', 'Rubio says the two countries are very close to a deal'),
    on('20 Feb 2026', 'US Supreme Court strikes down the earlier emergency tariffs'),
    on('6 Feb 2026', 'Framework for an interim trade agreement announced'),
    on('Aug 2025', 'US doubles tariffs on Indian goods to 50% over Russian oil'),
    on('13 Feb 2025', 'Modi and Trump set the $500 billion trade target'),
  ],
}, [
  '6b1e6a94cb00e2ed693193e8', // India-Canada investment pact
  '6af839d31c3f66b9c83466ac', // Canada-US talks
  '6ae3a90aff1293ca35a5849c', // Modi's Brussels visit
  '6ae28f658d4b1ab8e804e4d7', // India-EU free trade talks
  '6ae1a975a86d3e6575cf65f7', // India-US defence framework
]);

fill('Winter Session', '6b12caa9475729c1404c91af', {
  about: 'A short Winter Session of both Houses, from 21 to 30 December. The government has not yet published its list of Bills.',
  venue: 'New Delhi',
  highlights: [
    big('calendar', 'Dec 21–30', 'Session dates'),
    big('institution', '7', 'Expected sitting days'),
    big('doc', '12', 'Bills passed last session'),
  ],
  focus: [
    area('doc', 'Foreign funding (FCRA) amendment Bill'),
    area('coins', 'Supplementary demands for grants'),
    area('people', 'Opposition: session too short'),
  ],
  agenda: [
    on('Dec 21, 2026', 'Winter Session opens in both Houses'),
    on('Dec 30, 2026', 'Winter Session is due to end'),
  ],
  // The two dates ahead lead: the app lists these in place of the key dates.
  moments: [
    on('30 Dec 2026', 'Winter Session is due to end'),
    on('21 Dec 2026', 'Winter Session opens in both Houses'),
    on('9 Dec 2026', 'FCRA Bill committee to seek more time'),
    on('9 Dec 2026', 'FCRA Bill committee to hear 28 bodies and experts'),
    on('6 Dec 2026', 'Law Minister: FCRA Bill debate to follow the committee’s report'),
    on('5 Dec 2026', 'President summons both Houses for the Winter Session'),
    on('5 Dec 2026', 'Opposition says the session is too short'),
    on('4 Dec 2026', 'Government announces the session for 21–30 December'),
    on('3 Dec 2026', 'Delimitation package cleared; both Houses adjourn sine die'),
    on('1 Dec 2026', 'Lok Sabha passes the revised delimitation amendment'),
    on('30 Nov 2026', 'Sitting opens on a revised delimitation and women’s quota package'),
    on('13 Aug 2026', 'Monsoon Session adjourns with 12 Bills passed by both Houses'),
    on('12 Aug 2026', 'FCRA Bill sent to a joint parliamentary committee'),
    on('20 Jul 2026', 'Monsoon Session begins'),
    on('17 Apr 2026', 'First delimitation amendment fails in the Lok Sabha'),
    on('25 Mar 2026', 'FCRA amendment Bill introduced in the Lok Sabha'),
  ],
}, [
  '6b16aa58c655ff0d777bbb79', // External affairs committee
  '6b156369c655ff0d777bab17', // A campaign speech
], { ExpectedDate: '2026-12-21', ExpectedEndDate: '2026-12-30' });

fill('Union Budget', '6afa8117dd6f0ff7c8899427', {
  venue: 'New Delhi',
  // The last Budget's figures, to set this one against.
  highlights: [
    big('coins', '₹53.5 L cr', 'Total spending, 2026-27'),
    big('infra', '₹12.2 L cr', 'Capital expenditure, 2026-27'),
    big('target', '4.3%', 'Fiscal deficit target, 2026-27'),
    big('growth', '55.6%', 'Central debt to GDP, 2026-27'),
  ],
  focus: [
    area('infra', 'Capital spending'),
    area('target', 'Fiscal deficit path'),
    area('growth', 'Manufacturing and MSMEs'),
    area('coins', 'Capital gains and STT review'),
  ],
  agenda: [
    on('Nov 16, 2026', 'Pre-Budget consultations begin'),
    on('Feb 1, 2027', 'Union Budget expected in Parliament'),
  ],
  moments: [
    on('1 Feb 2027', 'Union Budget expected in Parliament'),
    on('13 Dec 2026', 'CII proposes a 4% deficit target and ₹12.7 lakh crore capex'),
    on('7 Dec 2026', 'Economists expect capital spending to rise about 6%'),
    on('7 Dec 2026', 'HSBC economist urges a stable Budget, without big tax changes'),
    on('6 Dec 2026', 'Calls to revise the price limit for affordable housing'),
    on('20 Nov 2026', 'Finance Minister holds the eighth pre-Budget consultation, with labour groups'),
    on('20 Nov 2026', 'Fertiliser subsidy expected to exceed its budget by ₹1 lakh crore'),
    on('20 Nov 2026', 'Government considers a new lender for manufacturing'),
    on('19 Nov 2026', 'Energy sector seeks a 20% duty cut on battery storage'),
    on('18 Nov 2026', 'Manufacturing and MSME groups give their views'),
    on('17 Nov 2026', 'Finance Minister plans a Gen Z session on the Budget'),
    on('16 Nov 2026', 'Finance Minister holds the first pre-Budget consultation'),
    on('16 Nov 2026', 'Government reviews capital gains and securities transaction taxes'),
    on('16 Nov 2026', 'Commerce Ministry seeks export measures'),
    on('1 Feb 2026', 'Union Budget 2026-27 presented'),
  ],
}, ['6afff4a649665c7cb3c061eb' /* a sports goods scheme */]);

// The Budget page shows no About box.
show('Budget about', feeds.IncidentDetails.updateOne(
  { _id: '6afa8117dd6f0ff7c8899427' }, { $unset: { 'Details.about': '' } }));
