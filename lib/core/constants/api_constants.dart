// API base URL.
//
// Defaults to the backend on Azure App Service, so an ordinary build is
// already pointed at production. Override it at compile time to run against
// another host:
//
//   flutter run --dart-define=API_BASE_URL=http://localhost:5001
//
// The Docker backend on the host is reachable as localhost from the iOS
// Simulator and macOS; use 10.0.2.2 for the Android emulator.
const String kBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue:
      'https://rudraa-webapi-f2adaudhg3cxcbad.southindia-01.azurewebsites.net',
);

// The live news-feed service is a separate deployment (the ingestion pipeline
// that crawls RSS/API sources). It exposes the public /api/news-feed endpoints
// and is unrelated to the election WebAPI above, so it gets its own base URL.
const String kNewsBaseUrl =
    'https://rudraa-livestream-c6efdfe9ahbubde0.southindia-01.azurewebsites.net';

// Host that serves shared article links (`/a/{articleId}`) and the platform
// association files that let a tapped link open the app instead of a browser.
// The election API serves both, so this follows [kBaseUrl] unless a deployment
// puts them behind a shorter, friendlier domain — these URLs are pasted into
// chat apps and read by people.
const String kShareBaseUrl = String.fromEnvironment(
  'SHARE_BASE_URL',
  defaultValue: kBaseUrl,
);
