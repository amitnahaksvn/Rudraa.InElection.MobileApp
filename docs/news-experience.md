# News reading experience

The screen follows the supplied “Quiet editorial” and “Context carousel” references: full-screen news photography, a dark reading panel, Lora headlines, Public Sans controls, and teal actions. Palette: background `#091314`, panel `#101D1E`, accent `#60E5D9`, category `#116B65`, reading text `#E0E9E8`. Text is left aligned; the photo remains the primary visual. Full-photo viewing preserves access to the uncropped source image. Fonts and OFL licenses are bundled for offline consistency.

First launch opens three swipeable welcome slides with Skip/Next/Start reading. Completion persists locally. Guests can read, explore, search loaded news, open timelines, and share. Like/Save opens a dismissible explanation, then the existing phone/OTP flow. Successful login returns to the same article and completes the requested action. No login appears on launch, in navigation, or when opening an empty saved list.

Home pages vertically through eligible articles. Every distinct article ID remains a page, including updates with similar headlines/photos. “Incident · Story begins” and “Event · Story update” describe its place in the story; “Story so far” opens the linked incident chronology. Large text keeps the action row available and allows the text panel to scroll when necessary. Full summaries and publisher links are in Read story. Share invokes the native share sheet with title, source, URL and an iPad popover anchor.

The main feed and timeline use the new `/api/NewsFeed` routes in the election API. See the API repository's `docs/curated-news-feed.md` for server configuration and rollout order. Cosmos access belongs exclusively to the API. Flutter also rejects feed items without a literal boolean `newsFeed: true`.

Run `flutter test` and `flutter analyze`. Tests cover guest launch, onboarding completion, strict eligibility, identity deduplication, vertical paging, cancelled and completed guest saves, share payloads, and small-screen/large-text action visibility. Native iOS compilation and a simulator visual review were completed.

`kBaseUrl` defaults to the Azure App Service host, so an ordinary build points at production. Override it for local work with `--dart-define=API_BASE_URL=http://localhost:5001` (use `10.0.2.2` on the Android emulator, which also needs a cleartext-traffic exception; iOS already carries an ATS exception for localhost). Deploy the API with `NewsCosmos__ConnectionString` configured before releasing this change, or the feed returns 503.
