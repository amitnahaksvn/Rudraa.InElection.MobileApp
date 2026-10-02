// Placeholder until the Firebase project is connected.
//
// Run `flutterfire configure --project=<firebase-project-id>` from the repo
// root: it replaces this file with the real options for Android and iOS.
// Nothing else needs to change — PushNotifications reads
// DefaultFirebaseOptions.currentPlatform exactly as the generated file
// exposes it, and treats the UnsupportedError thrown here as "push is not set
// up in this build": the app runs normally and the alerts switch says so.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => throw UnsupportedError(
    'Firebase is not configured for this build. '
    'Run `flutterfire configure` to generate lib/firebase_options.dart.',
  );
}
