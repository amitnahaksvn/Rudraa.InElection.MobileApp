# Major Events page: data

The page draws nothing of its own. It lists the Pulse events whose `type` is
`Summit`, `Tour`, `Event` or `NationalEvent` (see `_majorTypes` in
`major_events_page.dart`), and each event's page content comes from its record.

Basic fields (as for every Pulse event): `name`, `status` (`Upcoming`,
`Ongoing`, anything else counts as past), `type`, `tagline` (a `\n` breaks the
line), `actualStartDate` / `actualEndDate` (`yyyy-MM-dd`) or `expectedDate`
(`yyyy-MM`), `imageUrl` (the big card's picture).

`details`, all optional; a card with nothing to show is left out:

| key | what it does |
| --- | --- |
| `category` | the chip over the title |
| `venue` | the place beside the date |
| `heroArt` | `true` when `imageUrl` is drawn to sit at the card's right over a sky |
| `logo` | URL of a mark laid on the card's right (when not `heroArt`) |
| `tileImage`, `chip` | the small card's picture and orange label |
| `highlights` | `[{icon, image, value, label, sub}]`; `icon` is one of globe, handshake, institution, people, flag, calendar, trophy, star; `image` (a URL) wins over `icon` |
| `happening` | `{title, summary, image, source, at}`: the "What's Happening?" card, used when the event's incident has no development of its own |
| `didYouKnow`, `didYouKnowImage`, `learnMoreUrl` | the "Did You Know?" card; Learn More shows only with a URL |

"What's Happening?" is the event's newest development, from its incident.

`events.json` holds the records, and the app reads it from storage to fill in the picture and details of events the server lists. An event is shown only when its incident has Pulse enabled. `./upload.sh` puts it and the pictures in the
`MajorEvents/` folder of the Supabase `images` bucket.
