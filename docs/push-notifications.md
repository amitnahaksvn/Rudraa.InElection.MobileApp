# Push notifications

How Civix sends push notifications, what readers can control, and how each
piece is configured across the app, the API, Firebase, Apple and Google.
Server-side detail lives in the WebAPI repo, in
`docs/push-notifications.md`; this file covers the whole system.

## What readers get, and what they control

There are two kinds of alert. Each has its own switch under
**You → Settings**. Both are **off by default**, and both work for guests
without signing in.

| Switch | What arrives | How often | Opens |
|---|---|---|---|
| **High-priority alerts** | One push per breaking story, for stories graded Critical or High | At most 4 an hour | The article |
| **Daily & weekly summary** | Tonight's day summary, plus the week summary on Sundays | One each evening, plus one more on Sunday | The Summary tab, on Day or Week |

Readers can also control alerts from the phone's own settings:

- **Android:** each kind has its own notification channel ("High-priority
  news" and "Daily & weekly summary"). A reader can mute or restyle each one
  in system settings without touching the other.
- **iOS:** there is one notification permission for the whole app. Turning
  it off blocks both kinds. The in-app switches then say "Blocked in device
  settings", and tapping one explains where to fix it.

The app asks for notification permission only when a reader turns a
switch on, never at launch. If the reader denies it, the switch stays off.

## How it fits together

```
LiveStream (ingestion)          WebAPI (rudraa-webapi)                 Firebase / APNs        App
──────────────────────          ──────────────────────                 ───────────────        ───
writes FeedItems ──────────▶ HighPriorityNotifier ─┐
writes DaySummaries,         (every 3 min)          ├─▶ PushLedger ─▶ FCM topic ─▶ Android ─▶ switch joined
  WeeklySummaries ─────────▶ SummaryNotifier ───────┘   (send once)   ─▶ APNs ──────▶ iPhone    the topic
                             (every 3 min)
```

- **Topics, not device tokens.** Each switch subscribes the device to a
  Firebase Cloud Messaging topic. The API sends each alert once, to a topic.
  No device token reaches our servers, which is why guests can have alerts.
- **The API decides what to send, not LiveStream.** LiveStream writes news
  and summaries to Cosmos and knows nothing about push. The API polls Cosmos
  and owns the Firebase credentials, the sender and the dedupe table.
  LiveStream re-runs and backfills summaries, so sending from there would
  push them again.
- **Each alert is sent once**, even with several API instances running
  (see [Dedupe](#dedupe-the-push_notification-table)).

### Topics and links

| | High-priority | Summaries |
|---|---|---|
| FCM topic | `high-priority-news` | `news-summaries` |
| Link in the push (`data.link`) | `civix://article/<24-hex id>` | `civix://summary/day`, `civix://summary/week` |
| `data.kind` | `news` | `summary` |
| Android channel | `high_priority_news_silent`, high importance, no sound or vibration | `news_summaries_silent`, default importance, no sound or vibration |
| Android priority / TTL | high / 6 h | normal / 14 h |
| iOS | no sound | no sound |

The topic names, channel ids and link shapes are a contract between the app
and the API. Changing one side means changing the other.

## How a push works, step by step

### 1. The reader turns a switch on (app)

1. The reader turns on, say, **Daily & weekly summary**.
2. The app asks for notification permission. On iOS this is the system
   prompt; on Android 13+ it's `POST_NOTIFICATIONS`. If the reader declines,
   the switch stays off and shows "Blocked in device settings".
3. The choice is saved on the device (`summary_alerts = true`).
4. Firebase Messaging auto-init is turned on. This is the first time this
   install talks to Firebase at all. The Firebase SDK on the device gets a
   **registration token** from Google, which identifies this install to
   FCM. On iPhone, it first gets an **APNs device token** from Apple, and
   Firebase links the two.
5. The app calls `subscribeToTopic('news-summaries')`. The Firebase SDK
   sends the token and topic name **to Google**, which adds this install
   to the topic. The app then records `summary_topic_joined = true`.

### 2. Something worth sending appears (LiveStream → Cosmos)

- **Breaking news:** LiveStream grades an event Critical or High and writes
  its `FeedItems` row.
- **Summaries:** at 8:00 PM IST LiveStream writes today's `DaySummaries`
  document, and at 8:30 PM IST on Sundays the `WeeklySummaries` one.

LiveStream does nothing else; it doesn't know push exists.

### 3. The API decides to send (WebAPI)

1. Every 3 minutes, `HighPriorityNotifier` and `SummaryNotifier` read the
   latest rows from Cosmos.
2. Each candidate becomes a `PushAlert` with a unique key: the event id, or
   `summary-day-2026-10-03`. Anything already in the `push_notification`
   table is skipped.
3. The API inserts the row first. If another API instance got there first,
   the insert fails and this instance skips the alert, so only one sends it.
4. The API calls the Firebase Admin SDK, authenticating with the service
   account, with **one message addressed to a topic**, not to any device:
   ```json
   {
     "topic": "news-summaries",
     "notification": { "title": "Today in politics · Sat 3 Oct", "body": "…" },
     "data": { "link": "civix://summary/day", "kind": "summary", "eventId": "summary-day-2026-10-03", "articleId": "2026-10-03" },
     "android": { "priority": "normal", "ttl": "50400s", "notification": { "channel_id": "news_summaries_silent" } },
     "apns": { "payload": { "aps": {} } }
   }
   ```
5. If Firebase rejects the send, the row is deleted and the next round
   retries.

### 4. Firebase delivers (Google / Apple)

- Firebase expands the topic into every install subscribed to it.
- **Android:** FCM delivers directly through Google Play services.
- **iPhone:** FCM passes the message to Apple's push service (APNs), using
  the APNs auth key uploaded to Firebase. APNs then delivers it to the phone.
- A phone that's off or offline receives the message when it reconnects,
  unless the TTL (6 h for news, 14 h for summaries) has run out first.

### 5. The phone shows it, and the reader taps it (app)

- **App closed or in the background:** the operating system shows the
  notification. Android uses the channel named in the message. The app
  doesn't run.
- **App open:** iOS shows a banner; on Android the app re-posts it locally on
  the matching channel.
- **Tap:** the app reads `data.link`. `DeepLinkListener` checks it strictly:
  `civix://article/<24-hex id>` opens that article, and
  `civix://summary/day|week` opens the Summary tab on that kind. Anything else
  is ignored.

### 6. The reader turns the switch off

The app saves `false` and calls `unsubscribeFromTopic`. Google removes the
install from the topic and the next send skips it. If the phone is offline,
the unsubscribe is retried at the next launch.

## Device tokens: what is stored, and where

**We don't store device tokens anywhere: not in the API, not in Postgres,
not in Cosmos.** The app never reads the FCM token (no `getToken` call) and
never sends it to our servers. The API has no token endpoint or column.
`push_notification` records what was sent (a news event or a summary), not
who it was sent to.

| Token | Who holds it | Purpose |
|---|---|---|
| FCM registration token | The Firebase SDK on the device, and Google (FCM), which maps it to the topics the install joined | Lets Google deliver topic messages to this install |
| APNs device token (iPhone) | Apple, and Google (passed on by the Firebase SDK) | Lets FCM deliver through Apple |

What this means:

- **Guests get alerts.** Nothing is tied to a phone number or profile.
- **We can't target one person or device**, and we can't see who is
  subscribed. Firebase reports topic delivery only in aggregate.
- **Privacy:** the policy (`/legal/privacy`) says the token identifies the
  device to the push service only, is not linked to the reader's account,
  and is not stored by us. Store forms list it as *Device or other IDs* (Play)
  and *Device ID, not linked* (App Store), for app functionality only.
- **Personal alerts later** (e.g. "your saved story has an update") would
  mean storing tokens per user. That needs a new table, a token-refresh
  flow, and updates to the privacy policy and store forms.

`getAPNSToken()` in `push_notifications.dart` only checks that Apple has
issued a token before subscribing to a topic on iOS. The value is never
read or kept.

## Mobile app (this repo)

### Firebase project

| | |
|---|---|
| Project | **Civix**, id `civix-45bf2` (Spark plan) |
| Android app | `com.civix.app` |
| iOS app | `com.ampa.civix` (Team `PDBY98SCNB`) |

These were generated by
`flutterfire configure --project=civix-45bf2 --platforms=android,ios` and
are committed. They identify the app and are not secrets.

- `lib/firebase_options.dart`, which the app initialises from
- `android/app/google-services.json`, plus the
  `com.google.gms.google-services` Gradle plugin (`android/settings.gradle.kts`,
  `android/app/build.gradle.kts`)
- `ios/Runner/GoogleService-Info.plist`, added to the Runner target
- `firebase.json`, the FlutterFire CLI's own record

Re-run the same command if an app is added or a bundle id changes.

### Packages

`firebase_core`, `firebase_messaging` and `flutter_local_notifications`
(see `pubspec.yaml`). `flutter_local_notifications` needs core library
desugaring, which is enabled in `android/app/build.gradle.kts`.

### Code

| File | Role |
|---|---|
| `lib/core/notifications/push_notifications.dart` | Starts Firebase, joins and leaves topics, creates the Android channels, shows pushes that arrive while the app is open, and turns taps into links |
| `lib/core/storage/notification_storage.dart` | `AlertTopic` (topic names and storage keys); saves each switch's choice, and whether the device is on that topic |
| `lib/features/settings/presentation/pages/you_page.dart` | `_AlertsTile`, used once per `AlertTopic` |
| `lib/features/news/presentation/deep_link_listener.dart` | Opens the article or summary a tapped push names, with the same strict checks as shared links |
| `lib/features/summary/domain/summary_link.dart` | Accepts only `civix://summary/day` or `civix://summary/week` |
| `lib/main.dart` | `PushNotifications.init()` before `runApp`, plus a lifecycle observer that re-reads permission on resume |

How it behaves:

- **Startup:** `Firebase.initializeApp` has a 5-second timeout and never
  throws. If it fails (offline or misconfigured), the app runs normally and
  both switches read "Not available in this version".
- **Saved choice vs. topic membership:** these are stored separately
  (`high_priority_alerts` / `high_priority_topic_joined`, and
  `summary_alerts` / `summary_topic_joined`). A switch moved while offline is
  saved at once, and the topic call is retried on every launch.
- **Each launch re-joins** every topic that is switched on. That's harmless
  when already joined, and it repairs a reinstall or a rotated token.
- **iOS:** subscribing to a topic waits for the APNs token, up to 5 s.
- **App open:** iOS shows the push itself. Android doesn't, so the app
  re-posts it locally on the matching channel.
- **Taps:** if a tap launched the app, it's held until the navigator exists,
  then opened.

### Android configuration

`android/app/src/main/AndroidManifest.xml`:

- `android.permission.POST_NOTIFICATIONS`, asked for on Android 13+ when a
  switch is turned on
- `firebase_messaging_auto_init_enabled = false`, so a device never
  registers with Firebase until a switch is turned on
- `default_notification_channel_id = high_priority_news_silent` and
  `default_notification_icon = @drawable/ic_stat_notification` (a monochrome
  status-bar icon), used for pushes that arrive while the app is closed.
  The API names the channel explicitly in each push.

### iOS configuration

- `ios/Runner/Runner.entitlements`: `aps-environment = development`. Xcode
  replaces this with `production` from the App Store profile when exporting
  for TestFlight or the App Store.
- `ios/Runner/Info.plist`:
  - `FirebaseMessagingAutoInitEnabled = false`, the same opt-in rule as on
    Android
  - `UIBackgroundModes` includes `remote-notification`
- `ios/Podfile.lock` includes the Firebase pods. If `pod install` can't
  resolve `Firebase/CoreOnly`, run `pod install --repo-update`.
- Push only works on a real iPhone, not the Simulator.

## Server (WebAPI)

See `docs/push-notifications.md` in the WebAPI repo. In short:

- `HighPriorityNotifier`: every 3 min, reads `FeedItems` rows from the last
  3 hours graded critical, high or breaking. It sends new ones, at most 4 an
  hour; any over the limit are skipped and never sent.
- `SummaryNotifier`: every 3 min, reads the keys and write times of
  `DaySummaries` / `WeeklySummaries`. It sends tonight's day summary, and
  Sunday's week summary, once each. A new summary also clears the API's
  30-minute summary cache.
- Turned on by the App Service setting
  `PushNotifications__FirebaseCredentialsJson`.

### When summaries arrive

LiveStream's Hangfire jobs, in UTC:

| Job | Cron | IST |
|---|---|---|
| `day-summary` | `30 14 * * *` | 8:00 PM daily |
| `weekly-summary` | `0 15 * * 0` | 8:30 PM Sundays |

Each job includes a web-search verification step, so its finish time varies.
The API polls and sends whenever the summary actually lands, normally within
3 minutes. On Sundays, a reader with the summary switch on gets both
notifications.

## Accounts and secrets

| What | Where | Secret? |
|---|---|---|
| Firebase app config | Committed (see above) | No |
| APNs auth key (`.p8`, key id `89G8XDQAF4`, team-scoped, sandbox + production) | Uploaded to Firebase → Project settings → Cloud Messaging → Apple app configuration. Original kept offline by the account owner. | **Yes** |
| Push Notifications capability | Apple Developer → Identifiers → `com.ampa.civix` | — |
| App Store provisioning profile ("Civix App Store CI …", includes `aps-environment`) | GitHub secret `IOS_PROVISIONING_PROFILE_BASE64` on the MobileApp repo | **Yes** |
| Firebase Admin service account (JSON) | Azure App Service `rudraa-webapi` (rg `rg-AmPa`), setting `PushNotifications__FirebaseCredentialsJson` | **Yes** |

Never commit the `.p8`, the service-account JSON or a provisioning
profile.

### Rotating a credential

- **APNs key:** create a new key in Apple Developer → Keys, upload it in
  Firebase, then revoke the old key. One key serves both sandbox and
  production.
- **Service account:** Firebase → Service accounts → *Generate new private
  key*, update the Azure setting (the app restarts), then delete the old key
  in Google Cloud → IAM → Service accounts → Keys.
- **Provisioning profile:** if the App ID's capabilities change, the profile
  becomes Invalid. Edit and save it in Apple Developer, download it, and
  update `IOS_PROVISIONING_PROFILE_BASE64`. Don't re-run
  `setup_signing.rb` for this: it creates a new distribution certificate
  every time it runs.

## Testing

1. Install a build that includes push: TestFlight, Play internal, or run
   from Xcode or Android Studio on a real device.
2. Turn on a switch in You → Settings, and allow notifications.
3. Firebase console → **Messaging** → *New campaign* → *Notifications*.
   Target **Topic** `high-priority-news` or `news-summaries`. To test a tap,
   add the custom data `link = civix://summary/day` or
   `link = civix://article/<id>`.
4. Try it three ways: app closed (system tray), app in the background, and
   app open (Android re-posts it locally; iOS shows a banner).

Unit tests: `test/high_priority_alerts_test.dart` (app), and
`HighPriorityAlertsTests` / `SummaryAlertsTests` (API).

## Troubleshooting

| Symptom | Check |
|---|---|
| Switch says "Not available in this version" | Firebase didn't start: the device was offline at launch, or the build is missing `firebase_options.dart` |
| Switch says "Blocked in device settings" | Notifications are off for the app in system settings |
| Nothing arrives on iPhone, Android works | APNs key in Firebase; Push capability on the App ID; profile regenerated; testing on a real device |
| TestFlight archive fails on `aps-environment` | The provisioning profile predates the Push capability; regenerate it |
| Nothing arrives on either platform | API log stream: look for `High-priority alerts: checking every …` / `Summary alerts: checking every …`. `No Firebase service account is configured` means the Azure setting is missing or wrong |
| A summary push was never sent | It only goes out if written within 3 h and it's tonight's (or this week's). Check the `push_notification` table for `summary-day-<date>` |
| Tapping a summary push shows the previous day | The API clears its summary cache when it sees the new summary; check `SummaryNotifier` is running on the instance that served the request |
| Turn alerts off in an emergency | `PushNotifications__Enabled=false` (everything) or `PushNotifications__SummariesEnabled=false` (summaries only), as Azure app settings |
