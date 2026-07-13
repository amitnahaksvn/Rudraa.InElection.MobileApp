// API base URL.
//
// Production points at the backend on Render. For local development against the
// Docker backend on the host, swap kBaseUrl to the localhost URL below
// (reachable as localhost from the iOS Simulator and macOS; use 10.0.2.2 for the
// Android emulator).
const String kBaseUrl = 'https://rudraa-inelection-webapi.onrender.com';

// Local dev (Docker on host): 'http://localhost:5001'

// The live news-feed service is a separate deployment (the ingestion pipeline
// that crawls RSS/API sources). It exposes the public /api/news-feed endpoints
// and is unrelated to the election WebAPI above, so it gets its own base URL.
const String kNewsBaseUrl = 'https://rudraa-inelection-livestream.onrender.com';
