import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/locale_cubit.dart';
import '../../../../core/notifications/push_notifications.dart';
import '../../../../core/region/region.dart';
import '../../../../core/storage/notification_storage.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../news/presentation/pages/news_feed_page.dart';
import '../widgets/region_picker.dart';
import 'welcome_page.dart';

/// The steps of onboarding, in order.
enum OnboardingStep { language, intro, region, alerts }

/// First run: the reader's language, the intro slides, their country and time
/// zone, and which alerts to get. Every step can be skipped, and skipping one
/// leaves that preference as it was (English, the device's clock, no alerts).
///
/// A reader onboarded before the preference steps existed goes through them
/// once, without the slides ([includeIntro] false).
class OnboardingFlow extends StatefulWidget {
  final bool includeIntro;

  const OnboardingFlow({super.key, this.includeIntro = true});

  static const Key skipKey = ValueKey('onboardingSkip');
  static const Key continueKey = ValueKey('onboardingContinue');

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  late final List<OnboardingStep> _steps = [
    OnboardingStep.language,
    if (widget.includeIntro) OnboardingStep.intro,
    OnboardingStep.region,
    OnboardingStep.alerts,
  ];
  int _index = 0;
  bool _finishing = false;

  OnboardingStep get _step => _steps[_index];

  void _next() {
    if (_index == _steps.length - 1) {
      _finish();
    } else {
      setState(() => _index++);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    // The alerts step is the one-time offer, so the separate prompt is not
    // shown on top of the feed afterwards.
    await NotificationStorage.markOffered();
    await OnboardingStorage.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const NewsFeedPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final position = _steps
        .where((s) => s != OnboardingStep.intro)
        .toList()
        .indexOf(_step);
    final progress = (step: position + 1, of: _steps.length - (widget.includeIntro ? 1 : 0));
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      child: switch (_step) {
        OnboardingStep.language => _LanguageStep(
          key: const ValueKey(OnboardingStep.language),
          progress: progress,
          onDone: _next,
        ),
        OnboardingStep.intro => WelcomePage(
          key: const ValueKey(OnboardingStep.intro),
          onDone: _next,
        ),
        OnboardingStep.region => _RegionStep(
          key: const ValueKey(OnboardingStep.region),
          progress: progress,
          onDone: _next,
        ),
        OnboardingStep.alerts => _AlertsStep(
          key: const ValueKey(OnboardingStep.alerts),
          progress: progress,
          busy: _finishing,
          onDone: _next,
        ),
      },
    );
  }
}

typedef _Progress = ({int step, int of});

/// What every preference step shares: the brand, the step count, Skip, a
/// title over a line of explanation, the step's body, and one main button.
class _StepFrame extends StatelessWidget {
  final _Progress progress;
  final String title;
  final String subtitle;
  final Widget body;
  final String action;
  final VoidCallback? onAction;
  final VoidCallback? onSkip;
  final Widget? footnote;

  const _StepFrame({
    required this.progress,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.action,
    required this.onAction,
    required this.onSkip,
    this.footnote,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.05),
            radius: 1.15,
            colors: [
              c.accent.withValues(alpha: 0.22),
              c.accent.withValues(alpha: 0),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 12, 0),
                child: Row(
                  children: [
                    const AppLogo(size: 30, radius: 8),
                    const SizedBox(width: 10),
                    Text(
                      kAppName,
                      style: GoogleFonts.lora(
                        color: c.ink,
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      key: OnboardingFlow.skipKey,
                      onPressed: onSkip,
                      child: Text(
                        tr('Skip'),
                        style: GoogleFonts.publicSans(
                          color: c.inkSoft,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 20, 28, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        trf('Step {n} of {total}', {
                          'n': '${progress.step}',
                          'total': '${progress.of}',
                        }),
                        style: GoogleFonts.publicSans(
                          color: c.accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        style: GoogleFonts.lora(
                          color: c.ink,
                          fontSize: 28,
                          height: 1.18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        subtitle,
                        style: GoogleFonts.publicSans(
                          color: c.inkSoft,
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      body,
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        key: OnboardingFlow.continueKey,
                        style: FilledButton.styleFrom(
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: onAction,
                        child: Text(
                          action,
                          style: GoogleFonts.publicSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (footnote != null) ...[
                      const SizedBox(height: 12),
                      footnote!,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The app's language, which is also the language the news comes in.
///
/// Starts on the language already chosen, else the device's own if the app
/// has it. A tap switches the app at once, so the reader sees the rest of
/// onboarding in it.
class _LanguageStep extends StatefulWidget {
  final _Progress progress;
  final VoidCallback onDone;

  const _LanguageStep({super.key, required this.progress, required this.onDone});

  @override
  State<_LanguageStep> createState() => _LanguageStepState();
}

class _LanguageStepState extends State<_LanguageStep> {
  late String _selected = OnboardingStorage.languageChosen
      ? OnboardingStorage.languageCode
      : OnboardingStorage.languageFor(
          PlatformDispatcher.instance.locale.languageCode,
        ).code;

  Future<void> _choose(String code) async {
    setState(() => _selected = code);
    await context.read<LocaleCubit>().setLanguage(code);
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return _StepFrame(
      progress: widget.progress,
      title: tr('Choose your language'),
      subtitle: tr(
        'The app and the news will be in this language. You can change it later in Settings.',
      ),
      action: tr('Continue'),
      onAction: () async {
        if (_selected != OnboardingStorage.languageCode ||
            !OnboardingStorage.languageChosen) {
          await _choose(_selected);
        }
        widget.onDone();
      },
      onSkip: widget.onDone,
      body: Column(
        children: [
          for (final language in kAppLanguages) ...[
            Material(
              color: language.code == _selected ? c.accentSoft : c.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: language.code == _selected ? c.accent : c.border,
                ),
              ),
              child: InkWell(
                key: ValueKey('language:${language.code}'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => _choose(language.code),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              language.nativeName,
                              style: GoogleFonts.publicSans(
                                color: c.ink,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (language.nativeName != language.englishName)
                              Text(
                                language.englishName,
                                style: GoogleFonts.publicSans(
                                  color: c.inkSoft,
                                  fontSize: 13,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        language.code == _selected
                            ? Icons.check_circle_rounded
                            : Icons.circle_outlined,
                        color: language.code == _selected
                            ? c.accent
                            : c.inkFaint,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// The reader's country and time zone, which decide when alerts may arrive.
class _RegionStep extends StatefulWidget {
  final _Progress progress;
  final VoidCallback onDone;

  const _RegionStep({super.key, required this.progress, required this.onDone});

  @override
  State<_RegionStep> createState() => _RegionStepState();
}

class _RegionStepState extends State<_RegionStep> {
  late Country _country = Region.initialCountry();
  late String _zone = Region.suggestedZone(_country);

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return _StepFrame(
      progress: widget.progress,
      title: tr('Where are you reading from?'),
      subtitle: tr(
        'Alerts follow your time zone: no high-priority alerts between 9 PM and 6 AM your time.',
      ),
      action: tr('Continue'),
      onAction: () async {
        await OnboardingStorage.setRegion(_country.code, _zone);
        // Alerts already on move to this zone's topic now.
        await PushNotifications.refresh();
        widget.onDone();
      },
      onSkip: widget.onDone,
      body: RegionPicker(
        country: _country,
        zone: _zone,
        onChanged: (r) => setState(() {
          _country = r.country;
          _zone = r.zone;
        }),
      ),
      footnote: Text(
        tr('You can change this later in Settings.'),
        style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 12.5),
      ),
    );
  }
}

/// Which alerts to get. Both start on; "Turn on alerts" asks the system for
/// permission once, and Skip leaves every alert off.
class _AlertsStep extends StatefulWidget {
  final _Progress progress;
  final bool busy;
  final VoidCallback onDone;

  const _AlertsStep({
    super.key,
    required this.progress,
    required this.busy,
    required this.onDone,
  });

  static const Key breakingKey = ValueKey('onboardingBreaking');
  static const Key summaryKey = ValueKey('onboardingSummary');

  @override
  State<_AlertsStep> createState() => _AlertsStepState();
}

class _AlertsStepState extends State<_AlertsStep> {
  final Map<AlertTopic, bool> _wanted = {
    for (final topic in AlertTopic.values) topic: true,
  };
  bool _working = false;

  Future<void> _turnOn() async {
    if (_working) return;
    setState(() => _working = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    var result = PushToggleResult.done;
    for (final topic in AlertTopic.values) {
      if (!_wanted[topic]!) continue;
      result = await PushNotifications.setEnabled(topic, true);
      if (result != PushToggleResult.done) break;
    }
    if (result == PushToggleResult.permissionDenied) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            tr('Notifications are off for this app. You can turn them on later in You > Settings.'),
          ),
        ),
      );
    } else if (result == PushToggleResult.failed) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            tr('Could not turn on alerts. Try again from You > Settings.'),
          ),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _working = false);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final available = PushNotifications.isReady;
    final any = _wanted.values.any((on) => on);
    return _StepFrame(
      progress: widget.progress,
      title: tr('Stay ahead of the news'),
      subtitle: available
          ? tr('Choose what to be told about. You can change this anytime in You > Settings.')
          : tr('Alerts are not available on this device right now. You can turn them on later in You > Settings.'),
      action: available && any ? tr('Turn on alerts') : tr('Start reading'),
      onAction: widget.busy || _working
          ? null
          : available && any
          ? _turnOn
          : widget.onDone,
      onSkip: widget.busy || _working ? null : widget.onDone,
      body: Column(
        children: [
          _AlertChoice(
            key: _AlertsStep.breakingKey,
            icon: Icons.bolt_rounded,
            title: tr('Breaking election news'),
            body: tr(
              'Critical stories at any hour; other major stories between 6 AM and 9 PM your time.',
            ),
            value: _wanted[AlertTopic.highPriority]!,
            enabled: available,
            onChanged: (v) =>
                setState(() => _wanted[AlertTopic.highPriority] = v),
          ),
          const SizedBox(height: 10),
          _AlertChoice(
            key: _AlertsStep.summaryKey,
            icon: Icons.wb_twilight_rounded,
            title: tr('Daily and weekly summary'),
            body: tr('The day in one read each evening, and the week on Sunday.'),
            value: _wanted[AlertTopic.summaries]!,
            enabled: available,
            onChanged: (v) => setState(() => _wanted[AlertTopic.summaries] = v),
          ),
          if (_working) ...[
            const SizedBox(height: 18),
            Center(child: CircularProgressIndicator(color: c.accent)),
          ],
        ],
      ),
    );
  }
}

class _AlertChoice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _AlertChoice({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: c.accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.publicSans(
                    color: c.ink,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: GoogleFonts.publicSans(
                    color: c.inkSoft,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value && enabled,
            onChanged: enabled ? onChanged : null,
            activeThumbColor: c.onAccent,
            activeTrackColor: c.accent,
          ),
        ],
      ),
    );
  }
}
