# Releasing to Google Play and the App Store

What the repo already handles, and the one-time steps that need an account
owner. Keep this in step with the workflows in `.github/workflows/`.

For the full iOS path, from the bundle ID to submitting for review, see
[ios-app-store-release.md](ios-app-store-release.md).

## What is in place

| | Android (Play) | iOS (App Store) |
|---|---|---|
| App id | `in.civix.app` (permanent once published; `com.civix.app` was taken on Play) | `com.ampa.civix` |
| Release build | Signed App Bundle from `android/key.properties` | Signed IPA, manual signing on CI |
| CI | `android-play.yml`: tag `v*` → AAB → internal track | `ios-testflight.yml`: tag `v*` → TestFlight |
| Version | Release tag `v1.2.3` → `1.2.3` (name) + CI run number (code); shown on the You page | same |
| Network | `INTERNET` permission in the main manifest | ATS on, HTTPS only |
| Privacy policy | `$kBaseUrl/legal/privacy` (served by the API) | same |
| Account deletion | In app: You → Delete account | same |
| Push | FCM topics `high-priority-news` and `news-summaries` (two switches); `POST_NOTIFICATIONS` asked when either is switched on | `aps-environment`, `remote-notification` background mode |
| Privacy manifest | n/a | `ios/Runner/PrivacyInfo.xcprivacy` |
| Encryption export | n/a | `ITSAppUsesNonExemptEncryption = false` |

Pushing a tag such as `v1.0.12` builds and uploads both platforms as
version `1.0.12`; the tag is the version, and the You page shows it as
"Version 1.0.12 (build)". The build number comes from the CI run. A manual
run uses the newest `v*` tag. Tags must be up to three numbers (`v1.2.3`),
and each App Store release needs a higher version than the last.

## One-time setup

### 1. Firebase (push notifications)

Full reference: [push-notifications.md](push-notifications.md).


1. Done: Firebase project **Civix** (`civix-45bf2`) has the Android app
   (`in.civix.app`; the earlier `com.civix.app` registration is unused) and the iOS app (`com.ampa.civix`), and
   `flutterfire configure --project=civix-45bf2 --platforms=android,ios`
   has generated `lib/firebase_options.dart`, `google-services.json`,
   `GoogleService-Info.plist` and `firebase.json`. All are committed; their
   keys are identifiers, not secrets. Re-run the same command if an app is
   added or its id changes.
2. If Firebase fails to start on a device (offline, misconfigured), the app
   still runs normally and the alerts switch reads "Not available in this
   version".
3. iOS: in the Apple Developer portal create an **APNs auth key** (.p8) and
   upload it under Firebase → Project settings → Cloud Messaging → Apple app
   configuration.
4. API: Firebase → Project settings → Service accounts → *Generate new
   private key*. Put the JSON contents into the API's App Service setting
   (or Key Vault secret) `PushNotifications__FirebaseCredentialsJson`.
   Never commit it.

### 2. Android signing (Play)

1. Create the upload key once and keep it somewhere safe (losing it means a
   key reset request to Google):

   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA \
     -keysize 2048 -validity 10000 -alias upload
   ```

2. Local release builds: create `android/key.properties` (git-ignored):

   ```properties
   storeFile=/absolute/path/to/upload-keystore.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```

   Without it a release build is signed with the debug key, which Play
   rejects.
3. CI: add the secrets listed at the top of `android-play.yml`
   (`base64 -w0 upload-keystore.jks` for the keystore).
4. In Play Console, create the app and enrol in **Play App Signing**. Upload
   the first bundle by hand (the API cannot create the first release of a
   new app); after that add a service account with release permission as
   `PLAY_SERVICE_ACCOUNT_JSON` and CI uploads to the internal track.
5. Shared links: copy the **app signing key** SHA-256 from Play Console →
   Setup → App signing into the API setting `AppLinks__AndroidSha256__0`
   so `/.well-known/assetlinks.json` verifies and `https://…/a/<id>` links
   open the app.

### 3. iOS signing (App Store)

1. In the Apple Developer portal, enable **Push Notifications** on the
   `com.ampa.civix` App ID (Associated Domains is already on).
2. **Regenerate the App Store provisioning profile** after enabling push and
   update the `IOS_PROVISIONING_PROFILE_BASE64` secret. The old profile does
   not carry the `aps-environment` entitlement, so the archive fails to sign
   until it is replaced.

## Store listing answers

### Play Console → App content

- **Privacy policy:** `https://rudraa-webapi-f2adaudhg3cxcbad.southindia-01.azurewebsites.net/legal/privacy`
- **App access:** everything works without signing in. Sign-in uses an SMS
  code to an Indian number. Give reviewers a test number and code in
  Twilio Verify, or note that all features are reachable as a guest.
- **Ads:** no ads.
- **Data safety:**
  - *Phone number*: collected, linked, for app functionality and account
    management. Optional (guests use the app without it).
  - *Name* and *Other info* (gender, date of birth, social handles, party
    affiliation): optional, collected, for app functionality.
  - *App interactions* (likes, saves): collected, for app functionality.
  - *Device or other IDs*: the FCM push token, only when alerts are on,
    for app functionality.
  - Data is encrypted in transit; users can request deletion (in app).
  - No data shared with third parties for their own purposes, no tracking.
- **Target audience:** 13+ (the policy says the app is not directed at
  children under 13).
- **News app declaration:** Civix shows news, so complete the News apps
  declaration (publisher contact and sources).
- **Government apps / elections:** the app is not affiliated with the
  Election Commission or any party; say so in the description to avoid a
  misleading-claims rejection.

### App Store Connect → App Privacy

Match `PrivacyInfo.xcprivacy`: Phone Number, Name, Product Interaction,
Other Data — linked to the user, app functionality, no tracking. Add
**Device ID** (not linked, app functionality) for the push token. Firebase
Messaging ships its own privacy manifest, which Xcode merges.

### Both stores

- Screenshots: phone sizes only (the iOS target is iPhone-only; the app is
  portrait-only).
- Support URL / contact email: the address in the privacy policy.
- Age rating: news content; answer "infrequent/mild" for mature themes if
  the feed can carry violence in political news.
