# Adding a state election

The state election page is one template. Everything on it comes from data, so
a new election needs no app update.

## 1. The incident (backend, `IncidentDetails`)
`Type: StateElection`, `Name`, `Tagline`, `ImageUrl`, `Seats`, and an
`Election` object: `Description`, `ExpectedLabel`, `ExpectedNote`, `Voters`,
`LastResult`, `LastResultYear`, `PastResultYears`, `Milestones`,
`PartyCodes`, `ResultsUrl`.

## 2. The election file (Supabase `images/ElectionResults/<incidentId>.json`)
The file `ResultsUrl` points to. Upload with `docs/election-results/upload.sh`.
Every key below is optional.

| Key | What it does |
| --- | --- |
| `elections`, `earlierElections` | Past results, seats and parties |
| `manifestos`, `opinionPolls`, `voteSharePolls`, `estimates`, `exitPolls`, `keyIssues` | The manifestos and polls pages |
| `heroImage` | Picture across the head of the manifestos page |
| `manifestoParties` / `partyOrder` | Parties listed (in order) / sort order when picked by last result |
| `partyLogos` | Party mark by name (host the image under `ElectionAssets/`) |
| `partyColors` / `pollColors` | `#RRGGBB` by party name; polls palette wins on the polls page |
| `alliances` | `{"INDIA": ["SP", "Congress"]}`: an alliance's mark is its members' |
| `logo` on a poll | The pollster's logo |
| `template` | Wording and layout of the state page, below |

## 3. `template`
```json
"template": {
  "stateName": "Uttar Pradesh",
  "keyImpacts": ["critical"],
  "pages": {"seats": "{state} seats", "results": "{state} results",
            "polls": "{state} Polls", "manifestos": "{state} manifestos"},
  "sections": {"keyStories": {"title": "Key Stories", "link": "See all"},
               "explore": {"title": "Explore"},
               "milestones": {"title": "Milestones"}},
  "tiles": {"seats": {"caption": "Seats", "title": "Constituencies",
                      "icon": "map", "colors": ["#3B82F6", "#8B5CF6"]},
            "parties": {}, "results": {"caption": "Won in {year}"},
            "manifestos": {"detail": "Party promises"},
            "polls": {"hidden": true}}
}
```
Leave out anything that should read as usual. The Milestones section has no
link unless `sections.milestones.link` gives one (it opens the timeline). `hidden: true` removes a
section or tile. Icons: map, flag, chart, manifesto, poll, vote, people, city,
trophy, timeline, news, gavel, globe. `keyImpacts` are the impact levels shown
as key stories (critical, high, medium, low); the default is critical only.
