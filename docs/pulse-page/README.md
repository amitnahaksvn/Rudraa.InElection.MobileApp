# Pulse page

The Pulse page lists every incident that has `IsPulseEnabled` set to `true` in
the database. The app has no event list of its own: add or switch on an incident
and it appears by itself, within a few minutes.

- **Data:** `GET /api/NewsFeed/pulse` (events) and `/api/NewsFeed/pulse/page`
  (heading and subtitle).
- **Database:** `ElectionFeeds` (news database), collections `Incidents`,
  `IncidentDetails` and `PulsePage`.
- **Pictures:** Supabase storage, `images` bucket.
- **App code:** `lib/features/pulse/`.

## Enabled events

As of 13 December 2026: 18 events (7 ongoing, 9 upcoming, 2 ended). This table
is a snapshot; the API is the live list. PM Modi's Four-Nation Visit (order 3)
is switched off.

| Order | Event | Status | Date | Type | Template |
|---|---|---|---|---|---|
| 0 | G20 Summit 2026 | Ongoing | 13–15 Dec 2026 | `Summit` | Summit |
| 1 | Census 2027 | Ongoing | Feb 2027 (tentative) | `Briefing` | Briefing |
| 2 | India-US Trade Deal | Ongoing | Dec 2026 (tentative) | `Briefing` | Briefing |
| 4 | Nashik Kumbh Mela 2027 | Ongoing | 31 Oct 2026 – 24 Jul 2028 | `Festival` | Festival |
| 5 | Sabarimala Season 2026 | Ongoing | 16 Nov 2026 – 20 Jan 2027 | `Festival` | Festival |
| 6 | Russia-Ukraine War | Ongoing | No date | `Conflict` | Conflict |
| 7 | US-Iran Conflict | Ongoing | No date | `Conflict` | Conflict |
| 8 | Uttar Pradesh Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 9 | Punjab Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 10 | Uttarakhand Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 11 | Manipur Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 12 | Goa Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 13 | Parliament Winter Session 2026 | Upcoming | 21–30 Dec 2026 | `ParliamentSession` | Briefing |
| 14 | Union Budget 2027 | Upcoming | 1 Feb 2027 | `UnionBudget` | Briefing |
| 15 | IPL 2027 | Upcoming | Mar 2027 (tentative) | `Sports` | Sports |
| 16 | Magh Mela 2027 | Upcoming | 15 Jan 2027 (tentative) | `Festival` | Festival |
| 17 | BRICS Summit 2026 | Ended | Sep 2026 | `Summit` | Summit |
| 18 | PM Modi's Canada Visit 2026 | Ended | 11–12 Dec 2026 | `Tour` | Tour |

## Templates

Each event opens a page chosen by `IncidentDetails.Type`. A section with no data
is left out.

| Template | Types | Sections, in order |
|---|---|---|
| Summit | `Summit` | Why This Matters (`Details.why`), Summit Results (`Details.outcomes`, promoted when concluded), Key Highlights, Key Focus Areas, Latest Developments, Participating Countries & Guests (filterable), Key Moments (expandable) |
| Tour | `Tour`, any other or none | Interactive Multi-Stop Tour Route (`Details.participants` + `Details.agenda`), Deals & Deliverables (`Details.highlights`), Trip Overview (`Details.about`), Dispatches From The Tour, Key Moments |
| Briefing | `ParliamentSession`, `UnionBudget`, `Briefing` | In 10 Seconds (`Details.about`), Up Next date banner, Asymmetric By The Numbers (`Details.highlights`), On The Table (`Details.focus`), Latest Developments, How We Got Here |
| Conflict | `Conflict` | Involved Parties in header (`Details.participants`), Current Flashpoint, Compact Situation Numbers, Context (`Details.about`), Latest Dispatches, Escalation & Watch Timeline (WATCH / LATEST / ORIGIN) |
| Festival | `Festival` | Next Sacred Date spotlight with expandable Sacred Calendar (`Details.agenda`), Pilgrim Essentials (`Details.highlights`), About The Gathering (`Details.about`), Ground Updates, Recent Developments |
| Sports | `Sports` | Next Big Event (`Details.agenda`), Big Moves & Buzz (`Details.moments`), Scoreboard Numbers, Scrolling Franchise Strip (`Details.participants`), Latest Sports News, Season Roadmap |

Every event page, state elections included, has Follow (subscribes to the
incident) and Share actions in the header. Inside the vertical For You feed
(`FeedPulsePage`), each topic renders a lightweight, single-screen Pulse
Snapshot card with a direct CTA to open its full dossier. The Pulse Hub also
offers a **60s Brief** (`pulse_brief_page.dart`) summarizing every active and
upcoming Pulse with 1-line takeaways and key figures.

All non-election templates render at true mobile scale with domain-specific
palettes (`pulse_editorial_theme.dart`) and natural vertical scrolling, capping
long lists (moments, outcomes, countries) behind inline expand toggles so pages
stay concise and easy to scan. `Details.about` and `Details.why` are surfaced
as top-of-page reader hooks, with curated editorial fallbacks when omitted by
the server.

A state election page shows a status and majority magic-number pill in the hero
and leaves out the Polls or Manifestos tile while the state's results file has
none.

Everything else comes from the record. The Summit template is in
`summit_view.dart`; the other five templates and In-Feed Snapshot are in
`event_page.dart`; shared editorial themes and curated fallbacks are in
`pulse_editorial_theme.dart`.

## Adding an event

In `Incidents`:

| Field | What it does |
|---|---|
| `IsPulseEnabled` | `true` puts it on the page. |
| `EventOrder` | Position. The lowest is the large card at the top. Without it the event goes last. |
| `EventStatus` | `Upcoming`, `Ongoing`, `Ended`, `Extended` or `Suspended`. |
| `Name` | The title on the tile and page. |

In `IncidentDetails` (`_id` is the incident's id, as a string):

| Field | What it does |
|---|---|
| `Type` | Which template the page uses. |
| `Tagline` | The line under the title. |
| `ImageUrl` | The picture. Without it the app looks for `IncidentImage/<id>.jpg`; without either the tile is blank. |
| `ExpectedDate` | `yyyy-MM` or `yyyy-MM-dd`, where the date is not fixed. |
| `ActualStartDate`, `ActualEndDate` | `yyyy-MM-dd`, confirmed dates. |
| `Details.tentative` | `true` shows "Tentative" before the date. |
| `Details.venue` | The place. `category` and `about` are stored but not shown. |
| `Details.highlights` | `[{icon, value, label}]` |
| `Details.focus` | `[{icon, label}]` |
| `Details.guests` | Summit only: invited guests, `[{name, flag}]`, shown after the members. |
| `Details.hidden` | Ids of stories tagged to the incident that its page leaves out. The See All story view still shows them. |
| `Details.moments` | `[{date, text}]`, newest first: what has happened. Without it, the timeline uses the event's stories. |
| `Details.heroImage` | Summit only: the picture behind the title. `why` and `whyImage` are stored but not shown. |
| `Details.agenda` | `[{date, text}]`: agenda, key dates, timeline or fixtures. |
| `Details.participants` | Summit and Sports: `[{name, flag}]`, countries, or teams with no flag. |

Icons: `people`, `globe`, `leaf`, `handshake`, `flag`, `calendar`, `trophy`,
`star`, `institution`, `growth`, `coins`, `infra`, `target`, `doc`, and `chip`
(Summit only).

**Status and dates:** where `ActualStartDate` is set, the server works the status
out from the dates, except for `Extended` and `Suspended`. A start date with no
end date counts as a single day, so give a long-running event (a war) no start
date, or an end date too.

**Putting an event on top:** give it an `EventOrder` below the current lowest,
for example `-1`.

## Adding a parliament session

No app change is needed. Add the incident with `IsPulseEnabled: true`, an
`EventOrder` and `EventStatus: 'Upcoming'`, then its `IncidentDetails` record:

```js
{
  _id: '<the incident id, as a string>',
  Type: 'ParliamentSession',
  Tagline: 'One line under the title',
  ExpectedDate: '2027-07-19',
  ExpectedEndDate: '2027-08-13',
  Details: {
    venue: 'New Delhi',
    highlights: [{ icon: 'calendar', value: 'Jul 19', label: 'Session opens' }], // up to 4
    focus: [{ icon: 'doc', label: 'A Bill to watch' }],                          // up to 4
    moments: [                                                                   // furthest ahead first
      { date: '13 Aug 2027', text: 'Session is due to end' },
      { date: '19 Jul 2027', text: 'Session opens in both Houses' },
    ],
    hidden: [],                                                                  // unrelated story ids
  },
}
```

The dates in that example are made up. The Union Budget works the same way,
with `Type: 'UnionBudget'`.

## Scripts

Run from this folder. Each asks for the secret it needs and does not store it.

| Script | Needs | What it does |
|---|---|---|
| `upload.sh` | Supabase `service_role` key | Uploads the pictures in this folder. |
| `seed.sh` | News database connection string | Writes the heading and subtitle (`page.json`) and fills some missing picture links. |
| `enable.sh` | Same | Switches on the events added in December 2026, with tentative dates. |
| `details.sh` | Same | Sets names and types, and adds page details that are missing. |
| `summit.sh` | Same | Sets what the Summit template shows for G20 and BRICS. |
| `brics.sh` | Same | Sets the Key Moments and results of BRICS Summit 2026. |
| `summits.sh` | Same | Puts the Quad and ASEAN summits on the Pulse page. Both are switched off now; running this switches them on again. |
| `briefing.sh` | Same | Brings the Winter Session, Budget, Census and trade deal pages up to date. |
| `tour.sh` | Same | Brings the Four-Nation and Canada visit pages up to date. |
| `festival.sh` | Same | Brings the three festival pages up to date. |
| `pages.sh` | Same | Updates the conflicts and IPL, and hides off-topic stories. |
| `order.sh` | Same | Orders the page: ongoing, state elections, coming, ended. |
| `gaps.sh` | Same | Adds the missing lines, dates and moments of the trade deal, IPL and census. |
| `proper.sh` | Same | Updates the war timelines, and hides stories that do not belong on a page. |

`enable.sh` sets `IsPulseEnabled`, `EventStatus` and `EventOrder` again, and
`details.sh` sets names and some types again. Running them later undoes manual
changes to those fields.

The server side (`/pulse/page`) is in the `Rudraa.InElection.WebAPI` repository.

## To check

- Tentative dates, and the descriptions and timelines, were written from press
  reports and the news feed. Check them against official announcements.
- The US-Iran timeline stops at July 2026.
