# InElection — Mobile App (VantagePoint / Janmat)

Flutter iOS app for Indian political news and media bias analysis. Part of the AmPa / VantagePoint project.

- **Bundle ID:** `com.inelection.app`
- **Version:** 1.0.0+1
- **Platform:** iOS 13.0+
- **State management:** BLoC (flutter_bloc)
- **Architecture:** Feature-first clean architecture

---

## Prerequisites

### Tools

| Tool | Version | Notes |
|------|---------|-------|
| Flutter SDK | ≥ 3.10.7 | Located at `/Users/sweety/Work/flutter-sdk/flutter` — NOT in PATH, use full path |
| Dart SDK | Bundled with Flutter | |
| Xcode | 15+ | Required for iOS builds and signing |
| CocoaPods | Latest | `sudo gem install cocoapods` |
| Ruby | System or rbenv | Required by CocoaPods |

> **Flutter is not in PATH.** Always use the full binary path:
> `/Users/sweety/Work/flutter-sdk/flutter/bin/flutter`

### Apple Developer Account

Required for device builds and App Store / TestFlight distribution:

- An Apple Developer account enrolled in the **Apple Developer Program** (paid, $99/yr)
- **Team ID:** `PDBY98SCNB`
- At least one device registered in the [Apple Developer portal](https://developer.apple.com/account) (required for automatic code signing during archive)
- An **Apple Distribution certificate** installed in your Keychain (for distribution builds)
- An **App Store provisioning profile** for `com.inelection.app` (created in the portal)

---

## Project Structure

```
VantagePoint/
├── lib/
│   ├── main.dart
│   ├── app.dart
│   ├── core/
│   │   └── constants/
│   │       └── api_constants.dart     # API base URL
│   └── features/
│       ├── auth/                      # OTP login/signup (BLoC)
│       ├── parties/                   # Party profiles and listing
│       └── reels/                     # Political media reels
├── ios/
│   ├── ExportOptions.plist            # App Store export config (method: app-store)
│   └── Runner.xcworkspace
└── pubspec.yaml
```

---

## Environment Configuration

The API base URL lives in a single constant:

**File:** `lib/core/constants/api_constants.dart`

```dart
// Production (Railway)
const String kBaseUrl = 'https://rudraainelectionwebapi-production.up.railway.app';

// Local development
// const String kBaseUrl = 'http://localhost:5001';
```

Switch the comment to toggle between local and production. The backend API docs are available at:
`https://rudraainelectionwebapi-production.up.railway.app/scalar/v1`

---

## Setup

```bash
cd /Users/sweety/Work/AmPa/VantagePoint_Project/VantagePoint

# Install Flutter dependencies
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter pub get

# Verify Flutter environment
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter doctor
```

CocoaPods dependencies are installed automatically on first build.

---

## Running the App

### Chrome (web — fastest for UI development)

```bash
cd /Users/sweety/Work/AmPa/VantagePoint_Project/VantagePoint
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter run -d chrome --web-port 3000
```

App available at: `http://localhost:3000`

> Note: Some iOS-specific features (secure storage, native gestures) are not available in Chrome.

### iOS Simulator

```bash
# List available simulators
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter devices

# Run on a specific simulator
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter run -d <device-id>
```

### Physical iOS Device

Connect the device via USB, trust the Mac on the device, then:

```bash
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter run --release
```

The device must be registered in the Apple Developer portal.

---

## Building for Release

### Build iOS App (no signing — for CI or manual signing later)

```bash
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter build ios --release --no-codesign
```

Output: `build/ios/iphoneos/Runner.app`

### Build Release IPA (TestFlight / App Store)

Prerequisites before running this command:
1. At least one device registered in [Apple Developer portal](https://developer.apple.com/account)
2. Apple Distribution certificate installed in your Keychain
3. App Store provisioning profile created for `com.inelection.app`

```bash
cd /Users/sweety/Work/AmPa/VantagePoint_Project/VantagePoint

/Users/sweety/Work/flutter-sdk/flutter/bin/flutter build ipa --release \
  --export-options-plist=ios/ExportOptions.plist
```

Output: `build/ios/ipa/Runner.ipa`
Archive: `build/ios/archive/Runner.xcarchive`

The `ExportOptions.plist` is already configured for App Store distribution with automatic signing and Team ID `PDBY98SCNB`.

---

## Deployment

### 1. TestFlight

TestFlight lets you distribute the build to internal and external testers before App Store release.

#### Step 1 — Prepare App Store Connect

1. Go to [appstoreconnect.apple.com](https://appstoreconnect.apple.com)
2. Select your app (`com.inelection.app`) or create a new app:
   - Platform: iOS
   - Bundle ID: `com.inelection.app`
   - SKU: any unique string (e.g. `inelection-001`)

#### Step 2 — Build the IPA

Make sure `kBaseUrl` points to the production URL, then run:

```bash
cd /Users/sweety/Work/AmPa/VantagePoint_Project/VantagePoint

/Users/sweety/Work/flutter-sdk/flutter/bin/flutter build ipa --release \
  --export-options-plist=ios/ExportOptions.plist
```

#### Step 3 — Upload via Xcode Organizer (recommended)

1. Open Xcode
2. Menu: **Window → Organizer** (or `Shift + Cmd + O`)
3. Select the archive under **Archives**
4. Click **Distribute App**
5. Choose **App Store Connect** → **Upload**
6. Follow the prompts — Xcode handles signing and upload automatically

#### Step 4 — Upload via Transporter (alternative)

1. Download **Transporter** from the Mac App Store
2. Sign in with your Apple ID
3. Drag `build/ios/ipa/Runner.ipa` into Transporter
4. Click **Deliver**

#### Step 5 — Activate the build in TestFlight

1. Go to App Store Connect → your app → **TestFlight** tab
2. Wait for the build to finish processing (can take 5–30 minutes)
3. Under **Internal Testing**, click the **+** next to your testing group and select the build
4. For **External Testing**, click **Add External Testers**, fill in required metadata, and submit for Beta App Review (1–2 days)
5. Testers receive an email invite; they install the **TestFlight** app and accept the invite

---

### 2. App Store Release

Once testing is complete and the app is ready for public release:

#### Step 1 — Prepare the App Store listing

In **App Store Connect → your app → App Store** tab:

- **App Information:** Name, subtitle, category, age rating, privacy policy URL
- **Version Information (per version):**
  - Description (up to 4000 chars)
  - Keywords (up to 100 chars, comma-separated)
  - Support URL
  - What's New in This Version
- **Screenshots:** Required sizes — 6.7" (iPhone 16 Pro Max), 6.5" (iPhone 14 Plus), 5.5" (iPhone 8 Plus). iPad screenshots if targeting iPad.
- **App Preview videos** (optional)
- **Pricing:** Free or paid

#### Step 2 — Build and upload a release build

Bump the version in `pubspec.yaml` if needed (format: `major.minor.patch+buildNumber`):

```yaml
version: 1.0.1+2   # build-name: 1.0.1, build-number: 2
```

Then build and upload following the same steps as TestFlight (Steps 2–4 above). Use a new, higher build number each upload.

#### Step 3 — Select the build for release

1. In App Store Connect → your app → **App Store** tab → select the version
2. Click **Select a Build** and pick the uploaded build
3. Fill in any remaining required fields (export compliance — already handled by `ITSAppUsesNonExemptEncryption = false` in Info.plist)

#### Step 4 — Submit for review

1. Click **Add for Review** then **Submit to App Review**
2. Answer the content rights and advertising questions
3. Initial review typically takes **1–3 business days**

#### Step 5 — Release

After approval:
- **Manual release:** Click **Release This Version** in App Store Connect
- **Automatic release:** Enabled when you set release type to "Automatically release after App Review"
- **Phased release:** Roll out to 1% → 2% → 5% → 10% → 20% → 50% → 100% of users over 7 days

---

## Troubleshooting

### "No profiles for 'com.inelection.app' were found"

Xcode automatic signing requires at least one device registered in the Apple Developer portal. Go to [developer.apple.com](https://developer.apple.com/account) → Certificates, Identifiers & Profiles → Devices and register a device.

### "Communication with Apple failed: Your team has no devices"

Same as above — register at least one device UDID in the developer portal.

### "Runner has conflicting provisioning settings"

Automatic signing requires `CODE_SIGN_IDENTITY = "Apple Development"`. Check `ios/Runner.xcodeproj/project.pbxproj` and ensure the Release build configuration has `"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "Apple Development"`.

### Flutter not found

Use the full SDK path — Flutter is not installed in a standard location:
```bash
/Users/sweety/Work/flutter-sdk/flutter/bin/flutter --version
```

### CocoaPods errors on `flutter build`

```bash
cd ios && pod install --repo-update && cd ..
```

---

## Key Files Reference

| File | Purpose |
|------|---------|
| `lib/core/constants/api_constants.dart` | API base URL (switch prod/local here) |
| `ios/ExportOptions.plist` | App Store IPA export configuration |
| `ios/Runner/Info.plist` | iOS app metadata, permissions |
| `pubspec.yaml` | App version, dependencies |
