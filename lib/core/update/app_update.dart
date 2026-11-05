import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../branding/app_version.dart';
import '../localization/app_localizations.dart';
import '../network/api_client.dart';
import '../storage/onboarding_storage.dart';
import '../widgets/civic_widgets.dart';

/// What the API says about the store's version against this one
/// (`/api/AppConfig/version`).
class AppUpdateInfo {
  final String? latestVersion;
  final String? storeUrl;
  final bool updateAvailable;
  final bool updateRequired;
  final String? message;

  const AppUpdateInfo({
    this.latestVersion,
    this.storeUrl,
    this.updateAvailable = false,
    this.updateRequired = false,
    this.message,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) => AppUpdateInfo(
    latestVersion: json['latestVersion'] as String?,
    storeUrl: json['storeUrl'] as String?,
    updateAvailable: json['updateAvailable'] as bool? ?? false,
    updateRequired: json['updateRequired'] as bool? ?? false,
    message: json['message'] as String?,
  );
}

/// Tells the reader when a newer version is in the store, and takes them
/// there — or, on Android, updates in the app through Google Play.
///
/// Asked once a launch, after onboarding. "Later" holds that version's prompt
/// back for [snooze]; a build below the API's minimum gets a prompt that can't
/// be dismissed, for a change older builds can no longer be served through.
class AppUpdates {
  static const Duration snooze = Duration(days: 3);
  static const _snoozedVersionKey = 'update_snoozed_version';
  static const _snoozedAtKey = 'update_snoozed_at';

  /// The client the API is called with; tests replace it.
  @visibleForTesting
  static ApiClient client = const ApiClient(timeout: Duration(seconds: 15));

  static String get _platform => Platform.isIOS ? 'ios' : 'android';

  /// What the API says, or null when it can't be asked (offline, a debug build
  /// with no version, the web).
  static Future<AppUpdateInfo?> check() async {
    if (kIsWeb || AppVersion.name.isEmpty) return null;
    try {
      final data = await client.get(
        '/api/AppConfig/version?platform=$_platform'
        '&current=${Uri.encodeComponent(AppVersion.name)}',
      );
      return AppUpdateInfo.fromJson(data as Map<String, dynamic>);
    } catch (error) {
      debugPrint('Could not check for an update: $error');
      return null;
    }
  }

  /// Whether to prompt for [info] now: always when the update is required,
  /// otherwise unless the reader put this version off within [snooze].
  static Future<bool> shouldPrompt(AppUpdateInfo info, {DateTime? now}) async {
    if (info.updateRequired) return true;
    if (!info.updateAvailable) return false;
    final prefs = await SharedPreferences.getInstance();
    final version = prefs.getString(_snoozedVersionKey);
    final at = prefs.getInt(_snoozedAtKey);
    if (version != info.latestVersion || at == null) return true;
    final since = (now ?? DateTime.now()).difference(
      DateTime.fromMillisecondsSinceEpoch(at),
    );
    return since >= snooze;
  }

  static Future<void> putOff(AppUpdateInfo info) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_snoozedVersionKey, info.latestVersion ?? '');
    await prefs.setInt(_snoozedAtKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// Updates: on Android through Play's own update screen when Play has the
  /// update (an install from Play), else by opening the store page.
  static Future<void> update(AppUpdateInfo info) async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final play = await InAppUpdate.checkForUpdate();
        if (play.updateAvailability == UpdateAvailability.updateAvailable) {
          if (play.immediateUpdateAllowed) {
            await InAppUpdate.performImmediateUpdate();
            return;
          }
          if (play.flexibleUpdateAllowed) {
            await InAppUpdate.startFlexibleUpdate();
            await InAppUpdate.completeFlexibleUpdate();
            return;
          }
        }
      } catch (error) {
        // Not installed from Play (a sideload or a test build): the store page.
        debugPrint('Play in-app update unavailable: $error');
      }
    }
    final url = info.storeUrl;
    if (url == null || url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }
}

/// Checks for an update once the reader is past onboarding, and shows
/// [AppUpdateSheet] when there is one.
class AppUpdateHost extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final Duration delay;

  const AppUpdateHost({
    super.key,
    required this.navigatorKey,
    required this.child,
    this.delay = const Duration(seconds: 3),
  });

  @override
  State<AppUpdateHost> createState() => _AppUpdateHostState();
}

class _AppUpdateHostState extends State<AppUpdateHost> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    OnboardingStorage.completed.addListener(_maybeCheck);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeCheck());
  }

  @override
  void dispose() {
    OnboardingStorage.completed.removeListener(_maybeCheck);
    super.dispose();
  }

  Future<void> _maybeCheck() async {
    if (_checked || !OnboardingStorage.onboardingComplete) return;
    _checked = true;
    // Checked before any waiting: a build that can't say its version (a test,
    // the web) has nothing to compare.
    if (kIsWeb || AppVersion.name.isEmpty) return;
    // After the alerts offer has had its turn, so two sheets never rise at once.
    await Future<void>.delayed(widget.delay);
    final info = await AppUpdates.check();
    if (info == null || !mounted) return;
    if (!await AppUpdates.shouldPrompt(info)) return;
    final context = widget.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await AppUpdateSheet.show(context, info);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// "A new version is available": Update, or Later unless it is required.
class AppUpdateSheet extends StatelessWidget {
  final AppUpdateInfo info;

  const AppUpdateSheet({super.key, required this.info});

  static const Key updateKey = ValueKey('appUpdateNow');
  static const Key laterKey = ValueKey('appUpdateLater');

  static Future<void> show(BuildContext context, AppUpdateInfo info) async {
    final later = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: !info.updateRequired,
      isDismissible: !info.updateRequired,
      enableDrag: !info.updateRequired,
      isScrollControlled: true,
      builder: (_) => PopScope(
        canPop: !info.updateRequired,
        child: AppUpdateSheet(info: info),
      ),
    );
    if (later != false && !info.updateRequired) await AppUpdates.putOff(info);
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final version = info.latestVersion;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, info.updateRequired ? 24 : 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.system_update_rounded, color: colors.accent),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              info.updateRequired
                  ? tr('Update required')
                  : tr('A new version is available'),
              style: GoogleFonts.lora(
                color: colors.ink,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              info.updateRequired
                  ? tr(
                      'This version is no longer supported. Update to keep reading.',
                    )
                  : version == null
                  ? tr('Update for the latest features and fixes.')
                  : trf(
                      'Version {version} has the latest features and fixes.',
                      {'version': version},
                    ),
              style: GoogleFonts.publicSans(
                color: colors.inkSoft,
                fontSize: 14,
              ),
            ),
            if (info.message != null && info.message!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                info.message!,
                style: GoogleFonts.publicSans(
                  color: colors.inkSoft,
                  fontSize: 14,
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: updateKey,
              onPressed: () async {
                await AppUpdates.update(info);
                if (context.mounted && !info.updateRequired) {
                  Navigator.pop(context, false);
                }
              },
              child: Text(tr('Update now')),
            ),
            if (!info.updateRequired)
              TextButton(
                key: laterKey,
                onPressed: () => Navigator.pop(context, true),
                child: Text(tr('Later')),
              ),
          ],
        ),
      ),
    );
  }
}
