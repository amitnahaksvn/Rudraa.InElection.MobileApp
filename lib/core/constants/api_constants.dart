// API base URLs.
//
// Plain constants on purpose. To run against a backend on your own machine,
// comment out the live line and uncomment the local one below it; put it back
// before building anything you intend to ship.
//
// These used to be `String.fromEnvironment` with a `--dart-define` override,
// which is how a TestFlight build went out pointing at localhost. Flutter
// persists the last `--dart-define` into `ios/Flutter/Generated.xcconfig`, and
// an Xcode archive silently inherits it — so a build days later can carry a
// flag nobody typed. A plain constant cannot be overridden that way: what you
// read here is what ships.

/// The election API: news feed, parties, profiles, auth.
///
/// The iOS Simulator and macOS reach the host machine as `localhost`; the
/// Android emulator needs `10.0.2.2`.
// const String kBaseUrl =
//     'https://rudraa-webapi-f2adaudhg3cxcbad.southindia-01.azurewebsites.net';
const String kBaseUrl = 'http://localhost:5001'; // local (iOS Simulator / macOS)
// const String kBaseUrl = 'http://10.0.2.2:5001'; // local (Android emulator)

/// The live news-feed service is a separate deployment (the ingestion pipeline
/// that crawls RSS/API sources). It exposes the public /api/news-feed endpoints
/// and is unrelated to the election WebAPI above, so it gets its own base URL.
const String kNewsBaseUrl = 'https://stream.civixapp.in';

/// Host that serves shared article links (`/a/{articleId}`) and the platform
/// association files that let a tapped link open the app instead of a browser.
///
/// The election API serves both, and this is a custom domain bound to it — these
/// URLs are pasted into chat apps and read by people, so they are on the app's
/// own domain rather than the App Service's default hostname.
const String kShareBaseUrl = 'https://app.civixapp.in';

/// The hostname shares used before [kShareBaseUrl]. Links already passed on
/// carry it, so the app still claims it and still recognises it — see the
/// association entries in Runner.entitlements and AndroidManifest.xml.
const String kLegacyShareHost =
    'rudraa-webapi-f2adaudhg3cxcbad.southindia-01.azurewebsites.net';

/// The public website, on the app's own domain.
const String kWebsiteUrl = 'https://www.civixapp.in';

/// The public privacy policy, on the website. Also the URL given to App Store
/// Connect, so the two cannot drift apart.
const String kPrivacyPolicyUrl = '$kWebsiteUrl/privacy.html';
