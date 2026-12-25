import 'package:flutter/foundation.dart';

import 'analytics.dart';

/// Captures uncaught Flutter framework errors and uncaught async platform
/// exceptions so release crashes and runtime failures are never silently lost.
///
/// Logs concise, PII-free error metadata (runtimeType + source, no user input
/// or stack traces with local paths) to [Analytics.appError] and preserves
/// Flutter's standard error presentation in debug builds.
class ErrorReporter {
  static bool _installed = false;

  /// Installs global handlers for [FlutterError.onError] and
  /// [PlatformDispatcher.instance.onError]. Safe to call once at startup.
  static void install() {
    if (_installed) return;
    _installed = true;

    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      report(details.exception, details.stack, source: 'flutter_framework');
      if (previousFlutterError != null) {
        previousFlutterError(details);
      } else {
        FlutterError.presentError(details);
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      report(error, stack, source: 'platform_dispatcher');
      // Return false in debug so the debugger still pauses; return true in
      // release so an unhandled background async failure doesn't kill the UI.
      return !kDebugMode;
    };
  }

  /// Reports an error from a known [source] without ever throwing.
  static void report(
    Object error,
    StackTrace? stack, {
    String source = 'app',
  }) {
    final type = error.runtimeType.toString();
    if (kDebugMode) {
      debugPrint('ErrorReporter[$source] $type: $error');
    }
    Analytics.appError(source: source, errorType: type);
  }

  /// Resets install guard for unit tests.
  @visibleForTesting
  static void debugReset() => _installed = false;
}
