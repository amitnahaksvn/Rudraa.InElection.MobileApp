import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../storage/notification_storage.dart';
import '../storage/onboarding_storage.dart';
import '../widgets/civic_widgets.dart';
import 'push_notifications.dart';
import '../localization/app_localizations.dart';

/// Offers alerts once per install, shortly after the reader first reaches the
/// feed.
///
/// The app's own sheet comes first and the system permission prompt only on
/// "Turn on alerts": iOS shows its prompt once per install, and a reader who
/// refuses it can only undo that in device settings. Accepting turns on every
/// kind of alert; "Not now" leaves them off, and either way the sheet is not
/// shown again — the switches under You > Settings remain.
class AlertsPromptHost extends StatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  /// How long the feed is on screen before the sheet rises over it.
  final Duration delay;

  const AlertsPromptHost({
    super.key,
    required this.navigatorKey,
    required this.child,
    this.delay = const Duration(milliseconds: 1500),
  });

  @override
  State<AlertsPromptHost> createState() => _AlertsPromptHostState();
}

class _AlertsPromptHostState extends State<AlertsPromptHost> {
  bool _considered = false;

  @override
  void initState() {
    super.initState();
    OnboardingStorage.completed.addListener(_maybeOffer);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOffer());
  }

  @override
  void dispose() {
    OnboardingStorage.completed.removeListener(_maybeOffer);
    super.dispose();
  }

  Future<void> _maybeOffer() async {
    // Checked before any waiting: with no Firebase there is nothing to offer.
    if (_considered || !PushNotifications.isReady) return;
    if (!OnboardingStorage.onboardingComplete) return;
    _considered = true;
    await Future<void>.delayed(widget.delay);
    if (!mounted || !await PushNotifications.shouldOffer()) return;
    final context = widget.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await NotificationStorage.markOffered();
    if (!context.mounted) return;
    await AlertsPromptSheet.show(context, enable: PushNotifications.enableAll);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The one-time "turn on alerts?" sheet.
class AlertsPromptSheet extends StatefulWidget {
  final Future<PushToggleResult> Function() enable;

  const AlertsPromptSheet({super.key, required this.enable});

  static const Key enableKey = ValueKey('alertsPromptEnable');
  static const Key notNowKey = ValueKey('alertsPromptNotNow');

  /// Shows the sheet; [enable] runs on "Turn on alerts".
  static Future<void> show(
    BuildContext context, {
    required Future<PushToggleResult> Function() enable,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final result = await showModalBottomSheet<PushToggleResult>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => AlertsPromptSheet(enable: enable),
    );
    final message = switch (result) {
      PushToggleResult.done => tr(
        'Alerts are on. Change them anytime in Settings.',
      ),
      PushToggleResult.permissionDenied => tr(
        'Notifications are off for this app. Turn them on in your device '
        'settings, then in You > Settings.',
      ),
      PushToggleResult.failed => tr(
        'Could not turn on alerts. Try again from You > Settings.',
      ),
      null => null,
    };
    if (message != null) {
      messenger?.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  State<AlertsPromptSheet> createState() => _AlertsPromptSheetState();
}

class _AlertsPromptSheetState extends State<AlertsPromptSheet> {
  bool _busy = false;

  Future<void> _enable() async {
    setState(() => _busy = true);
    final result = await widget.enable();
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    Widget benefit(IconData icon, String title, String detail) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: colors.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.publicSans(
                    color: colors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: GoogleFonts.publicSans(
                    color: colors.inkSoft,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Stay ahead of the news'),
              style: GoogleFonts.lora(
                color: colors.ink,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr('Get a notification only when it matters.'),
              style: GoogleFonts.publicSans(
                color: colors.inkSoft,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 20),
            benefit(
              Icons.notifications_active_outlined,
              tr('Top election stories'),
              tr('Only the top stories.'),
            ),
            benefit(
              Icons.summarize_outlined,
              tr('Daily and weekly summary'),
              tr('The day in one read each evening, and the week on Sunday.'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: AlertsPromptSheet.enableKey,
              onPressed: _busy ? null : _enable,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr('Turn on alerts')),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: AlertsPromptSheet.notNowKey,
              onPressed: _busy ? null : () => Navigator.pop(context),
              style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
              child: Text(tr('Not now')),
            ),
            Text(
              tr('You can change this anytime in You > Settings.'),
              textAlign: TextAlign.center,
              style: GoogleFonts.publicSans(
                color: colors.inkFaint,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
