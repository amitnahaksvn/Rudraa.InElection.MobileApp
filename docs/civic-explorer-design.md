# Civic explorer

## Second visual pass

Keep cloud `#F6F7F9`, white `#FFFFFF`, ink `#161B2E`, slate `#5A6072`, teal `#0E8A86` and pale teal `#DCF1F0`. Use Inter throughout these browse screens: 30/26px page headings, 18px record titles, 14px reading text and 12px supporting labels. Reserve party colours for identity and results. Left-align content; use generous space between subjects and tighter spacing within a record.

The distinctive element is a civic route map on Explore: a prominent personal-support action, paired representatives, then separate promise and election journeys. Inside modules, the subject determines the layout: a seat ribbon for elections, an affidavit fact row for candidates, a benefit preview for schemes, a pledge completion summary for manifestos, and contribution-to-recipient flow for funding.

    Explore / Public life, explained
    [ Find support for you / eligibility action ]
    Know your representatives
    [ Political Parties ] [ Candidates ]
    [ Manifesto tracker / promises and progress ]
    [ Government schemes / benefits and applications ]
    [ Elections / contests and results ]
    [ Political funding / contributors and recipients ]

Critique before implementation: a grid of six matching icon cards would still feel generic. Use two compact representative tiles, quieter full-width promise/support rows and separate elections/funding routes instead. Do not add fabricated statistics or decorative charts to the hub. Make actual results visible on election cards before expansion. Replace tracked monospace labels and unexplained asset figures with readable, labelled facts. Keep help available in compact expandable disclosures so it does not push the first record off screen.

Purpose: help citizens inspect representatives, public promises, welfare support, elections, and political funding without implying that missing records mean zero or that a screening result is an official decision.

Design tokens: existing cloud #F6F7F9, white #FFFFFF, ink #161B2E, slate #5A6072, teal #0E8A86, pale teal #DCF1F0. Retain Inter for navigation/body and the app's existing display typography. Party colours identify parties only; status colours communicate recorded outcomes.

Explore uses a personal-support banner, two representative tiles and grouped routes to promises, schemes, elections and funding. Module pages share an introduction, searchable/filterable records, explicit result counts, and a path to evidence. Elections use dated expandable result panels; manifestos use a status distribution rather than an unexplained score; funding distinguishes donation records from bonds.

    Explore
    Understand who represents you
      Parties                 Candidates
    See what changes for you
      Manifesto tracker       Scheme eligibility
    Follow elections and money
      Elections               Political funding

Review: an identical six-card menu would repeat the current problem. Use task-based grouping at the hub and content-specific structures inside each module. Avoid a fabricated national dashboard: only display counts derived from the currently loaded records and label their scope.

## Implemented behavior

- Parties: recognition filters, alphabetical or Lok Sabha seat ordering, refresh, shared visual hierarchy and theme-aware details.
- Candidates: debounced search with stale-response protection, elected-only filter, election-specific browsing, 40-record pagination, existing candidate and public-profile drill-downs.
- Manifestos: search across parties, states and promise titles; level/year filters; status distribution and detail filters; existing document/evidence links; question submission confirmed only after a successful save, with retry on failure.
- Schemes: search benefits, filter by category/level/state, launch metadata and explicit missing application links. Three-step eligibility form validates inputs, captures BPL status, and explains potential matches, missing information and exclusions.
- Elections: searchable contests and dated, expandable party results; election-specific candidate links and the existing map. Uses both existing result stores without double-counting them.
- Funding: contributor-type filters and pagination, donation/bond overlap explanation, party distribution bars, party-finance drill-downs, source links and capped-history disclosure.

## Verification

The second visual pass passes Flutter analysis, the web preview build, and all 12 civic tests. Coverage includes search races, pagination, request shape, invalid progress, failed question persistence/retry, narrow phones with enlarged text, election result expansion in light/dark themes, missing results, and scheme-card navigation. Chrome review covers the Explore hub and all six browse modules, with eligibility steps and election expansion; the preview follows the system theme for dark-mode inspection. The previous full Flutter suite returned 70 passed and two failed; both failures reproduce on a clean `origin/main` snapshot (`news_experience_test.dart`: photograph proportion and full-summary expectations).

Backend application tests and production compilation pass. Read-only database checks verify query shapes, metadata, pagination, state coverage and filtering. Chrome mobile review covers the actual Flutter preview widgets. The production API constants are restored after local preview compilation.

See `Rudraa.InElection.WebAPI/docs/civic-data-audit.md` in the sibling backend repository for collection coverage, contract changes, remaining data gaps and rollout order. Backend changes must be deployed before releasing the updated mobile app. Work is local; no deployment or database mutation was performed.

## Detail profiles

Extend the same cloud/white/navy/slate/teal tokens and Inter type scale to profile pages. Keep party colour as an identity marker, with neutral text for readable numbers. Candidate layout: portrait and full name, contest summary, then pinned Overview / Declarations / Sources tabs. Party layout: compact identity, recorded parliamentary seats and working website/electoral-record actions, followed by the existing subject tabs. Use a 28px name, 22px key figures, 18px section headings and 13–15px reading text; constrain content to 840px and allow facts to wrap.

Review: a large decorative cover followed by another name and a simulated Follow button consumes space without answering a citizen's questions. Replace that with a compact profile and actual actions. Do not turn unknown declaration data into a clean record, shorten education to its first word, or imply party membership figures use a different unit than the API. Keep evidence accessible through actual source links.

    Candidate identity       Party identity
    Contest + outcome        Recorded parliamentary seats
    Overview | Declarations  Overview | History | Alliances | Elections | Finance
    Sources                  Leadership, ideas, presence and source links

Detail-profile verification: Flutter analysis and the web preview build pass, as do all 16 civic tests. The four new profile checks cover candidate tab navigation with 30% enlarged text in light/dark themes, source availability, missing case details, candidate retry, party retry and membership-unit conversion. Browser review covers actual candidate and party records, profile headers, declarations and election history. Production API constants are restored after compiling the local read-only preview.

## Candidate search follow-up

Reproduced live API failures: `mk stalin` and `M K Stalin` returned no candidates while `M. K. Stalin` matched; `Narendra  Modi` also failed. The backend now normalizes initials punctuation and matches search words across candidate names, recorded aliases and constituencies, retaining election and result filters and server-side pagination. Consecutive single-letter initials are grouped to avoid matching unrelated letters across names and constituencies. The candidate directory adds keyboard submission, clear search and an explicit all-elections action that retains the search text and rejects responses from the previous scope.

Verification: 18 civic Flutter tests, 34 backend application tests, Flutter analysis, web preview compilation and production API compilation pass. Read-only PostgreSQL requests confirm the reproduced search variants now match. The completed party election-history cards were also visually reviewed. The backend search fix remains local and requires deployment before live clients gain the new matching behavior.
