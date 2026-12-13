// The three festival pages (checked 14 Dec 2026). Run with festival.sh. Safe to
// run again: it replaces these lists and only adds to the hidden stories.
// Sources: the app's own stories; for bathing and temple dates, published
// calendars, which the authorities have not all confirmed.
const details = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds').IncidentDetails;
const on = (date, text) => ({ date, text });
const big = (icon, value, label) => ({ icon, value, label });
const fill = (name, id, part, hidden = []) => {
  const set = {};
  for (const [key, value] of Object.entries(part)) set[`Details.${key}`] = value;
  const update = { $set: set };
  if (hidden.length) update.$addToSet = { 'Details.hidden': { $each: hidden } };
  const r = details.updateOne({ _id: id }, update);
  print(`${name}: matched ${r.matchedCount}, changed ${r.modifiedCount}`);
};

fill('Nashik Kumbh', '6ac4f0485b4ee61143c80f51', {
  about: 'The Simhastha Kumbh on the Godavari at Nashik and Trimbakeshwar comes once in 12 years. The flag was hoisted on 31 October 2026, and the three main bathing days fall in August and September 2027.',
  highlights: [
    big('coins', '₹35,000 cr', 'For roads and public facilities'),
    big('star', '3', 'Main bathing days'),
    big('people', '40,000', 'Police planned'),
    big('calendar', '12 years', 'Between Kumbhs'),
  ],
  agenda: [
    on('Oct 31, 2026', 'Flag hoisting opens the Kumbh'),
    on('Dec 5, 2026', 'Trimbakeshwar temple closes for works, to Jan 31'),
    on('Aug 2, 2027', 'First Amrit Snan'),
    on('Aug 31, 2027', 'Second Amrit Snan'),
    on('Sep 11–12, 2027', 'Third Amrit Snan: Nashik, then Trimbakeshwar'),
    on('Jul 24, 2028', 'Kumbh closes'),
  ],
  moments: [
    on('12 Dec 2026', 'Millions expected in Nashik and Trimbakeshwar in 2027'),
    on('5 Dec 2026', 'Trimbakeshwar temple closes for 58 days of works'),
    on('16 Nov 2026', 'Police file a case over a fake Kumbh Instagram account'),
    on('31 Oct 2026', 'Flag hoisting opens the Kumbh'),
    on('26 Oct 2026', 'Maharashtra earmarks about ₹35,000 crore'),
    on('20 Oct 2026', 'Helicopter links and safety zones planned'),
    on('12 Oct 2026', 'Chief Minister Fadnavis reviews the works'),
  ],
});

fill('Sabarimala', '6ad5629b451965f7aeefa375', {
  about: 'The Mandala-Makaravilakku season at the Ayyappa temple in Kerala runs from mid-November to 20 January. Pilgrims book a darshan slot online or at spot-booking centres.',
  highlights: [
    big('people', '90,000', 'Daily darshan limit'),
    big('flag', '5,000+', 'Police and security personnel'),
    big('infra', '204', 'Special train services'),
    big('coins', '₹2 lakh', 'Life cover for each pilgrim'),
  ],
  agenda: [
    on('Nov 16, 2026', 'Temple opens for the season'),
    on('Dec 27, 2026', 'Mandala Pooja'),
    on('Dec 30, 2026', 'Reopens for Makaravilakku'),
    on('Jan 14, 2027', 'Makaravilakku'),
    on('Jan 20, 2027', 'Season closes'),
  ],
  moments: [
    on('12 Dec 2026', 'Heavy rush at the Sannidhanam and Malikappuram'),
    on('6 Dec 2026', 'Spot bookings held to 5,000 a day after a scuffle'),
    on('5 Dec 2026', 'Police halt vehicles as crowds surge'),
    on('4 Dec 2026', 'High Court raises the daily limit to 90,000'),
    on('30 Nov 2026', 'Season’s highest so far: 86,700 pilgrims'),
    on('25 Nov 2026', 'Southern Railway notifies 204 special train trips'),
    on('22 Nov 2026', '₹5,000 fine for dumping waste in the Pamba'),
    on('21 Nov 2026', 'Irumudi Kettu allowed as cabin baggage on flights'),
    on('16 Nov 2026', 'Temple opens for the season'),
    on('14 Nov 2026', 'Life insurance cover announced for pilgrims'),
  ],
}, ['6b02f35ad02e0dd34ab37849' /* egg prices */]);

fill('Magh Mela', '6b01e0786e6b73dd07a6cf03', {
  about: 'A yearly gathering at the Sangam in Prayagraj, with six main bathing days. Kalpavas begins on Paush Purnima, and Mauni Amavasya draws the biggest crowd. The dates are not officially confirmed.',
  highlights: [
    big('institution', '35', 'Bathing ghats'),
    big('flag', '9', 'Pontoon bridges'),
    big('infra', '2,800', 'Roadways buses'),
    big('coins', '₹200 cr', 'Budget'),
  ],
  moments: [
    on('11 Dec 2026', 'Unreserved special trains planned from Prayagraj'),
    on('9 Dec 2026', 'Railway police plan 1,200 extra personnel, drones and CCTV'),
    on('9 Dec 2026', 'Land levelling, power lines and pontoon bridges under way'),
    on('22 Nov 2026', 'Work begins on pontoon bridges and sand roads at the Sangam'),
    on('21 Nov 2026', 'Eight sectors, 35 ghats and nine pontoon bridges planned'),
    on('27 Aug 2026', 'First planning meeting: mela area to grow past 900 hectares'),
  ],
});
