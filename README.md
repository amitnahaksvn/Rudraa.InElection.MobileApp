# Civix — Mobile App (Android & iOS)

**Civix** (*"Beyond the headlines."*) is a cross-platform Flutter app for Indian political and civic news, multi-outlet event timelines, election coverage, daily/weekly summaries, and everyday civic vitals.

- **Android Application ID:** `in.civix.app` (Kotlin namespace: `com.civix.app`)
- **iOS Bundle ID:** `com.ampa.civix` (iOS 15.0+, Apple Team ID `PDBY98SCNB`)
- **Deep Links:** `https://app.civixapp.in/{a,m,p}/<id>` and `civix://{article,manifesto,pulse,summary}/...`
- **State Management:** BLoC / Cubit (`flutter_bloc`) + `ValueNotifier`
- **Languages:** English, Hindi, Telugu, Odia, Kannada, Tamil, Bengali (with server-driven `RemoteStrings` overrides)

---

## Core Modules (`lib/features/`)

| Module | Purpose |
|---|---|
| `news/` & `reels/` | Photo-led vertical-swipe feed (`For You`, `Around You`, `Following`, `Top Stories`, `Good News`), multi-outlet `Story so far` timelines, coverage comparison, search, bookmarks, offline feed snapshot |
| `pulse/` | Server-driven major events & elections hub (2027 State Assembly Elections, Parliament sessions, Union Budget, summits, polls, results, manifestos, constituency maps, official ECI voter checklist) |
| `summary/` | Daily and weekly political roundups accessible from the center navigation action |
| `vitals/` | Local weather, AQI, fuel/LPG/CNG prices by state, gold/silver, forex, and market indices |
| `explore/`, `map/`, `parties/`, `candidates/` | Lok Sabha general election results, interactive India political map, parties, candidate profiles, and side-by-side candidate comparison |
| `manifesto/`, `schemes/`, `finance/`, `comments/`, `watch/` | Built civic modules gated via server-driven `FeatureFlags` (`/api/AppConfig/features`) |
| `auth/`, `profile/`, `settings/`, `notifications/`, `ads/` | Guest-first browsing, OTP sign-in, Data Saver, 3-way theme, topic-based FCM/APNs push alerts & 30-day inbox, AdMob + direct native ads |

---

## Prerequisites & Local Setup

- **Flutter SDK:** `3.44.4` (pinned in CI) or compatible Dart `^3.10.7`
- **Android:** JDK 17, Android SDK (release builds use R8 minification via `android/app/proguard-rules.pro` and optional `android/key.properties`)
- **iOS:** Xcode 15+ (Swift Package Manager + CocoaPods)

```bash
# Install packages
flutter pub get

# Static analysis
flutter analyze --no-fatal-infos

# Run unit and widget test suite
flutter test
```

### API Environments

Production endpoints are defined in `lib/core/constants/api_constants.dart`:
- **Election & Civic WebAPI (`kBaseUrl`):** Azure App Service (`rudraa-webapi-...azurewebsites.net`)
- **Live News Feed (`kNewsBaseUrl`):** `https://stream.civixapp.in`
- **Share & Deep-Link Host (`kShareBaseUrl`):** `https://app.civixapp.in`

---

## CI/CD & Store Distribution

| Workflow | Trigger | What it does |
|---|---|---|
| `.github/workflows/ci.yml` | PRs & pushes to `main` | Runs `flutter analyze` and `flutter test` on Flutter `3.44.4` |
| `.github/workflows/android-play.yml` | `v*` tags & manual dispatch | Builds signed AAB + R8 `mapping.txt` and uploads to Google Play (`internal` / `alpha` / `beta` / `production`) |
| `.github/workflows/ios-testflight.yml` | `v*` tags & manual dispatch | Builds signed IPA on macOS and uploads to TestFlight |

For store checklists, signing, push notifications, and Pulse event authoring, see:
- `docs/store-release.md`
- `docs/ios-app-store-release.md`
- `docs/push-notifications.md`
- `docs/pulse-page/README.md`
- `docs/civic-explorer-design.md`
