# First release — Pavan changes

Source: `First Release.pages` supplied by the user (two pages). Work is limited to the 19 rows whose Founder column is Pavan. The unassigned “Remove Save icon from main screen” note was not treated as a Pavan assignment.

Branch: `codex/pavan-first-release`, initially based on `origin/main` at `1c9ad40`; merged the latest main at `bd613a5` on 26 September 2026. The merge preserves upstream’s hidden Explore features alongside the responsive layout and removal of eligibility navigation.

## Implementation checklist

| Source row | Requirement | Implementation |
| --- | --- | --- |
| Feed 1 | Return to newest feed after standby | After 30 minutes in the background, dismiss secondary routes, select the main feed and refresh. Brief interruptions preserve the current route. Threshold: `NewsFeedPage.standbyInterval`. |
| Feed 2 | Pull to refresh | Pull down at the first article or empty feed; wait for refresh completion. Swiping back from later articles does not trigger refresh. |
| Feed 3 | Story So Far events and sources | Retain event navigation and add individually selectable publisher labels that open the chosen report within the chronology. |
| Feed 4 | Exclude low-priority feed items | Filter main-feed reads and bloc ingestion. Follow filtered pagination; retain all timeline/direct-article reads. Empty filtered batches allow loading more. |
| Feed 5 | Show priority | Explicit Critical, High, Medium, Low or not-rated labels on chronology entries. |
| Explore 1 | Design and taglines | Responsive destination rows and concise descriptions centred on representatives and voting. |
| Explore 4 | India General Election information only | Show Lok Sabha general elections; exclude Assembly contests and named parliamentary by-elections (the API uses LokSabha for both). |
| Explore 7 | Essential party information | Replace detailed tabs with identity, representation, a brief description, essential facts, official source link and leadership. |
| Explore 8 | Relevant leader order | Current service, role seniority, supplied display order, recent tenure, stable person ID. No alphabetic prominence. Candidate directory already has server-side relevance ordering. |
| Explore 10 | Leader information redesign | Larger uncropped portrait, full-screen zoom, photo credit where supplied, clearer identity hierarchy and existing public records. Uses the resolution supplied by the API; image replacement remains Amit’s item. |
| Explore 11 | Remove Check My Eligibility | Remove both Explore and Schemes navigation entry points. |
| Map 1 | General-election map only | Remove Assembly selector; requests use `lok_sabha`. |
| Map 2 | Design and labels | Clearer title/legend, named state/UT picker, accessible year buttons, theme-aware missing-data fills, scrollable results and large-text layout. Ignore superseded year requests and avoid presenting old results under a new year. |
| Profile 1 | Look and feel | Quieter section typography, reading/preferences introduction, consistent theme colours and clearer screen-mode selection. |
| Profile 2 | Saved and linked articles | The supplied screenshot is the Liked articles screen showing HTTP 401. Replace repeat-Retry with Sign in, preserve the list route, reload after successful authentication and refresh account interaction state. Fix the asynchronous setState callback in list refresh. |
| Profile 3 | System screen mode | System / Light / Dark choices, persisted in order. Migrate the previous boolean setting; new installs default to System. |
| Profile 4 | Dark mode consistency | Read inherited brightness on feed, settings, saved/liked lists, search, publisher-page chrome and composer; improve secondary-text contrast and map states. Device theme changes update open routes. Publisher website content retains the publisher’s own styling. |
| Profile 5 | Brief terms and sources | Replace the long register with short use, official-record, profile/photo and news-source explanations, available offline. |
| Profile 6 | Simplify edit profile | Hide social editors while preserving existing social values when other profile fields are saved. |

## Scope boundaries

Amit’s removals (Manifesto Tracker, Government Schemes and Political Funding) are now included through the merge from main. Party-data updates, replacement leader photos and historical map ingestion remain separate. The current live map API exposed only 2024 during review; this change does not invent older election results.

No backend changes or deployment were performed. The backend main branch was fetched for read-only diagnosis.

## Validation

- `flutter analyze --no-pub`: no issues found.
- Full Flutter test suite: 100 passed; the two failures below also reproduce on unchanged main.
- `flutter build web --no-pub`: release build succeeded. The build reports an existing missing CupertinoIcons font warning.
- `git diff --check`: passed.
- Behavioral coverage: standby duration, route return, top-only pull refresh, filtered pagination, source-report navigation, priority labels, saved/liked reauthentication, leader ranking, theme migration/persistence and device brightness changes.
- Layout coverage: Explore, general elections, map/state results, leader profile and terms at 320px width with 1.3x text in light and dark themes.
- Profile coverage: editing visible fields preserves hidden social values.
- Browser review: phone-sized Explore, party profile, election directory and light/dark map using the local Flutter preview; corrected the Explore overflow and identified the API’s by-election classification.
- Native-device standby and a real OTP login still need device acceptance testing; automated tests simulate lifecycle and successful sign-in without sending an OTP.

Two existing reader-layout tests reproduce on an untouched copy of main at `1c9ad40`:

1. `The photograph takes a third of the screen and the story the rest` — expected photo height 295.4, actual 337.6.
2. `The summary arrives whole at the seventy-five word cap` — the existing summary layout exceeds its line limit.

These are outside the changes in this branch and have not been hidden or disabled.
