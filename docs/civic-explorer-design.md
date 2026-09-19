# Civic explorer

Purpose: help citizens inspect representatives, public promises, welfare support, elections, and political funding without implying that missing records mean zero or that a screening result is an official decision.

Design tokens: existing cloud #F6F7F9, white #FFFFFF, ink #161B2E, slate #5A6072, teal #0E8A86, pale teal #DCF1F0. Retain Inter for navigation/body and the app's existing display typography. Party colours identify parties only; status colours communicate recorded outcomes.

Explore uses three task groups with generous, left-aligned question headings and compact navigable rows. Module pages share an introduction, searchable/filterable records, explicit result counts, and a path to evidence. Elections use dated expandable result panels; manifestos use a status distribution rather than an unexplained score; funding distinguishes donation records from bonds.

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

Flutter analysis passes. Eight civic tests cover search races, pagination, request shape, invalid progress, failed question persistence/retry, and narrow phones with enlarged text. The full Flutter suite initially returned 70 passed and two failed; both failures reproduce on a clean `origin/main` snapshot (`news_experience_test.dart`: photograph proportion and full-summary expectations).

Backend application tests and production compilation pass. Read-only database checks verify query shapes, metadata, pagination, state coverage and filtering. Chrome mobile review covers the actual Flutter preview widgets. The production API constants are restored after local preview compilation.

See `Rudraa.InElection.WebAPI/docs/civic-data-audit.md` in the sibling backend repository for collection coverage, contract changes, remaining data gaps and rollout order. Backend changes must be deployed before releasing the updated mobile app. Work is local; no deployment or database mutation was performed.
