// The Four-Nation Visit and Canada Visit pages (checked 14 Dec 2026). Run with
// tour.sh. Safe to run again: it replaces these lists.
// Sources: the app's own stories; the MEA's itinerary (7 Dec, via DD India);
// Tribune, ANI and IANS on Prague; Gulf News and The Wire on Canada;
// Business Today on the Czech target; the EU Council (9 Dec) on the EU deal;
// Tribune and India TV on Miami.
const details = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds').IncidentDetails;
const on = (date, text) => ({ date, text });
const big = (icon, value, label) => ({ icon, value, label });
const fill = (name, id, tagline, part) => {
  const set = { Tagline: tagline };
  for (const [key, value] of Object.entries(part)) set[`Details.${key}`] = value;
  const r = details.updateOne({ _id: id }, { $set: set });
  print(`${name}: matched ${r.matchedCount}, changed ${r.modifiedCount}`);
};

fill('Four-Nation Visit', '6b19fa33bf2847f49e6cd900', 'At the G20 in Miami, with the EU trade deal to follow', {
  category: 'Visit',
  about: 'A 10–17 December tour of the Czech Republic, Canada, the United States and Belgium. Ties with the Czech Republic became a Strategic Partnership and trade talks with Canada concluded. The G20 summit and talks in Brussels follow.',
  highlights: [
    big('globe', '4', 'Countries in 8 days'),
    big('growth', '2×', 'Czech trade target, by 2030'),
    big('handshake', 'C$70 bn', 'Canada trade target for 2030'),
    big('calendar', 'Dec 16', 'India–EU trade deal signing'),
  ],
  agenda: [
    on('Dec 10–11', 'Prague: ties raised to a Strategic Partnership'),
    on('Dec 11–12', 'Canada: trade deal talks concluded'),
    on('Dec 14–15', 'Miami: G20 Summit and talks with Trump'),
    on('Dec 16–17', 'Brussels: EU trade deal signing and Belgium’s PM'),
  ],
  moments: [
    on('13 Dec 2026', 'Trump confirms he will meet Modi at the summit'),
    on('13 Dec 2026', 'Modi arrives in Miami for the G20 summit'),
    on('13 Dec 2026', 'Modi leaves Canada for the G20 summit in the United States'),
    on('12 Dec 2026', 'India and Canada conclude trade agreement talks'),
    on('12 Dec 2026', 'Modi and Carney agree to work together against terrorism'),
    on('11 Dec 2026', 'Modi arrives in Canada after the Czech visit'),
    on('11 Dec 2026', 'India and the Czech Republic become strategic partners'),
    on('11 Dec 2026', 'The two aim to at least double trade by 2030'),
    on('11 Dec 2026', 'Seven pacts, including nuclear, defence and health, in Prague'),
    on('10 Dec 2026', 'Modi begins the four-country tour'),
    on('9 Dec 2026', 'EU Council clears the India–EU trade deal for signing'),
  ],
});

fill('Canada Visit', '6ae460509a48d062ece80ff6', 'Trade talks concluded, with 21 agreements and initiatives', {
  category: 'Visit',
  about: 'The first bilateral visit to Canada by an Indian Prime Minister since 2015. The two sides concluded talks on a trade agreement, which they aim to sign in 2027, and widened defence, security and energy ties.',
  highlights: [
    big('doc', '21', 'Agreements and initiatives'),
    big('growth', 'C$70 bn', 'Trade target for 2030'),
    big('coins', '97.8%', 'Tariff lines Canada makes duty-free'),
    big('calendar', '2027', 'Trade deal due to be signed'),
  ],
  agenda: [
    on('Dec 11', 'Toronto: diaspora event at Rogers Centre'),
    on('Dec 12', 'Ottawa: talks with PM Carney; trade talks concluded'),
    on('Dec 13', 'Modi leaves for the G20 summit'),
    on('2027', 'Trade agreement due to be signed'),
  ],
  moments: [
    on('13 Dec 2026', 'Modi leaves Canada for the G20 summit'),
    on('12 Dec 2026', 'Trade agreement talks concluded'),
    on('12 Dec 2026', 'Defence cooperation and classified-information pacts agreed'),
    on('12 Dec 2026', 'Joint security task force on terrorism and organised crime set up'),
    on('12 Dec 2026', 'Nuclear, uranium and energy cooperation to deepen'),
    on('12 Dec 2026', 'Five education and mobility initiatives announced'),
    on('12 Dec 2026', 'Ceremonial welcome on Parliament Hill'),
    on('11 Dec 2026', 'Modi arrives in Toronto after the Czech visit'),
    on('4 Dec 2026', 'Visit dates of 11–12 December announced'),
  ],
});
