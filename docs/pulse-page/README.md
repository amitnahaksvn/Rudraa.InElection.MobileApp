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

As of 13 December 2026: 19 events (7 ongoing, 10 upcoming, 2 ended). This table
is a snapshot; the API is the live list.

| Order | Event | Status | Date | Type | Template |
|---|---|---|---|---|---|
| 0 | G20 Summit 2026 | Ongoing | 13–15 Dec 2026 | `Summit` | Summit |
| 1 | Parliament Winter Session 2026 | Upcoming | 21–30 Dec 2026 | `ParliamentSession` | Briefing |
| 2 | Union Budget 2027 | Upcoming | 1 Feb 2027 | `UnionBudget` | Briefing |
| 3 | Uttar Pradesh Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 4 | Punjab Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 5 | Uttarakhand Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 6 | Manipur Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 7 | Goa Assembly Election 2027 | Upcoming | Feb 2027 | `StateElection` | State election |
| 8 | Census 2027 | Upcoming | Feb 2027 (tentative) | `Briefing` | Briefing |
| 9 | IPL 2027 | Upcoming | Mar 2027 (tentative) | `Sports` | Sports |
| 10 | India-US Trade Deal | Ongoing | Dec 2026 (tentative) | `Briefing` | Briefing |
| 11 | PM Modi's Four-Nation Visit 2026 | Ongoing | 10–17 Dec 2026 | `Tour` | Summit |
| 12 | Nashik Kumbh Mela 2027 | Ongoing | 31 Oct 2026 – 24 Jul 2028 | `Festival` | Festival |
| 13 | Sabarimala Season 2026 | Ongoing | 16 Nov 2026 – 20 Jan 2027 | `Festival` | Festival |
| 14 | Russia-Ukraine War | Ongoing | No date | `Conflict` | Conflict |
| 15 | US-Iran Conflict | Ongoing | No date | `Conflict` | Conflict |
| 16 | Magh Mela 2027 | Upcoming | 15 Jan 2027 (tentative) | `Festival` | Festival |
| 22 | BRICS Summit 2026 | Ended | Sep 2026 | `Summit` | Summit |
| 23 | PM Modi's Canada Visit 2026 | Ended | 11–12 Dec 2026 | `Tour` | Summit |

## Templates

Each event opens a page chosen by `IncidentDetails.Type`. A section with no data
is left out.

| Template | Types | Sections, in order |
|---|---|---|
| Summit | `Summit` | Key Focus Areas (up to 5), Latest Developments, Participating Countries (one scrolling row), Key Moments (newest 10) |
| Tour | `Tour`, any other or none | Highlights, About, Latest Developments, Agenda, Participants |
| Briefing | `ParliamentSession`, `UnionBudget`, `Briefing` | Highlights, About, Focus Areas, Latest Developments, Key Dates, Follow |
| Conflict | `Conflict` | What is Happening, Latest Developments, Timeline, Parties Involved, Follow |
| Festival | `Festival` | Highlights, Key Dates, About, Latest Developments |
| Sports | `Sports` | Highlights, Teams, Key Dates, About the Tournament, Latest Developments |

All templates share the same header (name, line, dates and venue over the
picture), headings, photo cards and timeline (`pulse_parts.dart`). Latest
Developments shows up to 10 of the incident's stories, with See All. Every page
fits one screen.

Where the screen has room, the other templates end with a timeline of older
stories (at least 3 lines, up to 10). A timeline is headed Key Moments when it
comes from `Details.moments` or from three or more critical stories, and Earlier
Updates otherwise. Its See All lists the moments and leads to all stories.

Everything else comes from the record. The Summit template is in
`summit_view.dart`; the others, and the choice by type (`eventLayout`), are in
`event_page.dart`.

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
| `Details.category`, `venue`, `about` | What the "About the" heading calls it, the place and the description. |
| `Details.highlights` | `[{icon, value, label}]` |
| `Details.focus` | `[{icon, label}]` |
| `Details.guests` | Summit only: invited guests, `[{name, flag}]`, shown after the members. |
| `Details.hidden` | Ids of stories tagged to the incident that its page leaves out. The See All story view still shows them. |
| `Details.moments` | `[{date, text}]`, newest first: what has happened. Without it, the timeline uses the event's stories. |
| `Details.heroImage` | Summit only: the picture behind the title. `why` and `whyImage` are stored but not shown. |
| `Details.agenda` | `[{date, text}]`: agenda, key dates, timeline or fixtures. |
| `Details.participants` | `[{name, flag}]`: countries, or teams with no flag. |

Icons: `people`, `globe`, `leaf`, `handshake`, `flag`, `calendar`, `trophy`,
`star`, `institution`, `growth`, `coins`, `infra`, `target`, `doc`, and `chip`
(Summit only).

**Status and dates:** where `ActualStartDate` is set, the server works the status
out from the dates, except for `Extended` and `Suspended`. A start date with no
end date counts as a single day, so give a long-running event (a war) no start
date, or an end date too.

**Putting an event on top:** give it an `EventOrder` below the current lowest,
for example `-1`.

## Scripts

Run from this folder. Each asks for the secret it needs and does not store it.

| Script | Needs | What it does |
|---|---|---|
| `upload.sh` | Supabase `service_role` key | Uploads the pictures in this folder. |
| `seed.sh` | News database connection string | Writes the heading and subtitle (`page.json`) and fills some missing picture links. |
| `enable.sh` | Same | Switches on the events added in December 2026, with tentative dates. |
| `details.sh` | Same | Sets names and types, and adds page details that are missing. |
| `summit.sh` | Same | Sets what the Summit template shows for G20 and BRICS. |
| `gaps.sh` | Same | Adds the missing lines, dates and moments of the trade deal, IPL and census. |
| `proper.sh` | Same | Updates the war timelines and BRICS moments, and hides stories that do not belong on a page. |

`enable.sh` sets `IsPulseEnabled`, `EventStatus` and `EventOrder` again, and
`details.sh` sets names and some types again. Running them later undoes manual
changes to those fields.

The server side (`/pulse/page`) is in the `Rudraa.InElection.WebAPI` repository.

## To check

- Tentative dates, and the descriptions and timelines, were written from press
  reports and the news feed. Check them against official announcements.
- The US-Iran timeline stops at July 2026.
