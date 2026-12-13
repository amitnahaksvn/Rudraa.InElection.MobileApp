# Parliament / Budget session pages

One file per session, named after the event's incident id:
`SessionData/<incidentId>.json` in the Supabase `images` bucket. The app reads
it when the session page opens; no app update is needed to add a session.

All fields are optional; a section with no data is not shown.

| field | what it feeds |
| --- | --- |
| `highlights[].title` | bullets in Key Highlights |
| `highlightImage` | picture beside the highlights (any public URL) |
| `billCount`, `billLabel` | the big number and caption in Bills at a Glance |
| `bills[].name/status` | the "View Details" list (button hidden when empty) |
| `watch[]` | What to Watch checklist |
| `watchUrl` | "Learn More" button |
| `scheduleUrl` | "View Full Schedule" link on the calendar |
| `liveUrl`, `liveLabel`, `liveNote` | the Follow Live Updates banner |
| `offDays[]` | yyyy-MM-dd dates dimmed on the calendar (weekends are dimmed already) |
| `sittingDays[]` | weekend dates when the House does sit |

Dates, title, tagline and hero image come from the event itself
(`/api/NewsFeed/pulse`). To add a session: create its event, copy a file here
to `<incidentId>.json`, edit it, run `./upload.sh`.
