// What the summit template shows. Run with summit.sh. Sets these fields.
const feeds = db.getSiblingDB(process.env.NEWS_DATABASE || 'ElectionFeeds');
const globe = 'https://qxydqiyqingyojqdbtvf.supabase.co/storage/v1/object/public/images/PulsePage/globe-night.jpg';
const f = (icon, label) => ({ icon, label });
// "Name flag" pairs, split at the last space.
const list = (text) => text.split(', ').map((c) => ({ name: c.slice(0, c.lastIndexOf(' ')), flag: c.slice(c.lastIndexOf(' ') + 1) }));
for (const [id, fields] of [
  ['6afb6744dd6f0ff7c88a096c', { // G20 Summit 2026
    'Details.moments': [
      ['14 Dec 2026', 'Two-day summit due to open at Trump National Doral Miami'],
      ['13 Dec 2026', 'PM Modi arrives in Miami from Ottawa'],
      ['13 Dec 2026', 'China’s President Xi Jinping arrives in Miami'],
      ['13 Dec 2026', 'Trump confirms he will meet Modi on the sidelines'],
      ['13 Dec 2026', 'Trump says Russia’s President Putin will join by video'],
      ['12 Dec 2026', 'Trump to sign a Vietnam trade deal at the summit'],
      ['11 Dec 2026', 'China’s President Xi Jinping set to attend'],
      ['10 Dec 2026', 'Rubio rules out an India–US trade deal announcement'],
      ['10 Dec 2026', 'Modi’s four-nation tour, with the summit, announced'],
      ['8 Dec 2026', 'Foreign Secretary Misri criticises Pakistan in invite row'],
      ['8 Dec 2026', 'US envoy hints at a major development before Modi’s visit'],
      ['4 Dec 2026', 'Russia’s President Putin seen likely to stay away'],
      ['3 Dec 2026', 'Saudi Crown Prince Mohammed bin Salman to skip'],
      ['Dec 2025', 'The US takes over the G20 presidency'],
      ['Nov 2025', 'US says South Africa will not be invited'],
    ].map(([date, text]) => ({ date, text })),
    Tagline: 'World leaders meet in Miami, with India–US trade and global growth in focus.',
    'Details.why': 'The G20 brings together major economies. This year the US agenda centres on cutting regulation, secure and affordable energy, and AI and new technology.',
    'Details.whyImage': globe,
    'Details.focus': [f('growth', 'Global Growth'), f('handshake', 'Trade & Investment'), f('bolt', 'Energy Security'),
      f('chip', 'AI & Technology'), f('people', 'Geopolitical Cooperation')],
    // Expected attendance as of 13 Dec 2026 (Wikipedia, 2026 G20 Miami summit).
    // South Africa was not invited.
    'Details.participants': list('USA 🇺🇸, India 🇮🇳, China 🇨🇳, Russia 🇷🇺, UK 🇬🇧, France 🇫🇷, Germany 🇩🇪, Japan 🇯🇵, Italy 🇮🇹, Canada 🇨🇦, ' +
      'Brazil 🇧🇷, Mexico 🇲🇽, Argentina 🇦🇷, Australia 🇦🇺, Indonesia 🇮🇩, S. Korea 🇰🇷, Turkey 🇹🇷, Saudi Arabia 🇸🇦, EU 🇪🇺, African Union 🌍'),
    'Details.guests': list('Armenia 🇦🇲, Azerbaijan 🇦🇿, Egypt 🇪🇬, Finland 🇫🇮, Ireland 🇮🇪, Kazakhstan 🇰🇿, Kenya 🇰🇪, Netherlands 🇳🇱, ' +
      'Nigeria 🇳🇬, Norway 🇳🇴, Poland 🇵🇱, Qatar 🇶🇦, Singapore 🇸🇬, Spain 🇪🇸, UAE 🇦🇪, Uzbekistan 🇺🇿, Vietnam 🇻🇳'),
  }],
  ['6aa2fc973971ee1e4727f659', { // BRICS Summit 2026
    'Details.why': 'BRICS brings together major emerging economies to work on trade, development finance and global governance.',
    'Details.whyImage': globe,
    'Details.focus': [f('infra', 'Resilience'), f('chip', 'Innovation'), f('handshake', 'Cooperation'), f('leaf', 'Sustainability')],
    'Details.participants': list('Brazil 🇧🇷, Russia 🇷🇺, India 🇮🇳, China 🇨🇳, South Africa 🇿🇦, Egypt 🇪🇬, Ethiopia 🇪🇹, Indonesia 🇮🇩, ' +
      'Iran 🇮🇷, Saudi Arabia 🇸🇦, UAE 🇦🇪'),
  }],
]) printjson(feeds.IncidentDetails.updateOne({ _id: id }, { $set: fields }));
