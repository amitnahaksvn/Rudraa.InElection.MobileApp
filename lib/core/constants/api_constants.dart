// API base URL.
//
// Production points at the backend on Azure App Service. For local development
// against the Docker backend on the host, swap kBaseUrl to the localhost URL
// below (reachable as localhost from the iOS Simulator and macOS; use 10.0.2.2
// for the Android emulator).
const String kBaseUrl =
    'https://rudraa-webapi-f2adaudhg3cxcbad.southindia-01.azurewebsites.net';

// Local dev (Docker on host): 'http://localhost:5001'

// The live news-feed service is a separate deployment (the ingestion pipeline
// that crawls RSS/API sources). It exposes the public /api/news-feed endpoints
// and is unrelated to the election WebAPI above, so it gets its own base URL.
const String kNewsBaseUrl =
    'https://rudraa-livestream-c6efdfe9ahbubde0.southindia-01.azurewebsites.net';
