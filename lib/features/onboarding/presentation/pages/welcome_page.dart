import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/branding/app_brand.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../news/presentation/pages/news_feed_page.dart';
import '../../../../core/localization/app_localizations.dart';

/// First-run introduction. Reading never depends on creating an account.
///
/// Three slides, one per part of the app: the feed, the story timeline behind
/// each article, and the civic records in Explore and the map. It follows the
/// device's light or dark appearance, with a soft teal glow at the top.
class WelcomePage extends StatefulWidget {
  /// What finishing or skipping the slides leads to. Within the onboarding
  /// flow, the next step; on its own, the feed.
  final VoidCallback? onDone;

  const WelcomePage({super.key, this.onDone});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _pager = PageController();
  int _index = 0;
  bool _finishing = false;
  static List<({String title, String body})> get _slides => [
    (
      title: tr("India's news,\none story at a time."),
      body:
          tr('Swipe up through the stories shaping the country. Open any one to go beyond the headline.'),
    ),
    (
      title: tr('Every story\nhas a history.'),
      body:
          tr('Tap “Story so far” to follow a story from the incident that started it to where it stands today, with every source that reported it.'),
    ),
    (
      title: tr('Know who\nrepresents you.'),
      body:
          tr('Explore parties, candidates and election results across India, drawn from public records.'),
    ),
  ];

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    if (widget.onDone != null) return widget.onDone!();
    setState(() => _finishing = true);
    await OnboardingStorage.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const NewsFeedPage()),
      (_) => false,
    );
  }

  void _next() {
    if (_index == _slides.length - 1) {
      _finish();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      // Not `nextPage` with a zero duration: a driven scroll asserts on one,
      // so a reader with Reduce Motion turned on could not get past the
      // first slide.
      _pager.jumpToPage(_index + 1);
    } else {
      _pager.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final last = _index == _slides.length - 1;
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
                      onPressed: _finishing ? null : _finish,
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
                child: PageView.builder(
                  controller: _pager,
                  itemCount: _slides.length,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return LayoutBuilder(
                      builder: (context, constraints) => SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 24,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _Panel(
                                  child: switch (index) {
                                    0 => const _FeedIllustration(),
                                    1 => const _TimelineIllustration(),
                                    _ => const _CivicIllustration(),
                                  },
                                ),
                                const SizedBox(height: 36),
                                Text(
                                  slide.title,
                                  style: GoogleFonts.lora(
                                    color: c.ink,
                                    fontSize: 32,
                                    height: 1.16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  slide.body,
                                  style: GoogleFonts.publicSans(
                                    color: c.inkSoft,
                                    fontSize: 16,
                                    height: 1.55,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 12, 28, 24),
                child: Column(
                  children: [
                    Semantics(
                      label: trf('Introduction {n} of {total}', {'n': '${_index + 1}', 'total': '${_slides.length}'}),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          _slides.length,
                          (i) => AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: i == _index ? 28 : 7,
                            height: 7,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: i == _index ? c.accent : c.border,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _finishing ? null : _next,
                        child: Text(
                          last && widget.onDone == null
                              ? tr('Start reading')
                              : tr('Next'),
                          style: GoogleFonts.publicSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr('No account needed to explore'),
                      style: GoogleFonts.publicSans(
                        color: c.inkSoft,
                        fontSize: 12.5,
                      ),
                    ),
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

/// The rounded, softly outlined card each slide's illustration sits in.
class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.border),
      ),
      child: child,
    );
  }
}

/// Slide 1: a story card with the swipe that brings the next one.
class _FeedIllustration extends StatelessWidget {
  const _FeedIllustration();

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The photo a story opens with, drawn as a lit panel.
        Container(
          height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.accentSoft, c.surface2],
            ),
          ),
          alignment: Alignment.center,
          child: Icon(Icons.public_rounded, color: c.accent, size: 40),
        ),
        const SizedBox(height: 16),
        Text(
          kAppTagline,
          style: GoogleFonts.lora(
            color: c.ink,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        const _Line(widthFactor: 0.92),
        const SizedBox(height: 7),
        const _Line(widthFactor: 0.64),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(Icons.keyboard_arrow_up_rounded, color: c.accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tr('Swipe up for the next story'),
                style: GoogleFonts.publicSans(
                  color: c.inkSoft,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Slide 2: how a story develops, as the "Story so far" timeline shows it.
class _TimelineIllustration extends StatelessWidget {
  const _TimelineIllustration();

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('STORY SO FAR'),
          style: GoogleFonts.publicSans(
            color: c.accent,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 16),
        _Step(
          label: tr('Incident'),
          detail: tr('Where the story begins'),
          sources: tr('2 sources'),
          filled: true,
        ),
        const _Rail(),
        _Step(
          label: tr('Update'),
          detail: tr('A new development'),
          sources: tr('5 sources'),
        ),
        const _Rail(),
        _Step(
          label: tr('Latest'),
          detail: tr('Where it stands today'),
          sources: tr('3 sources'),
          last: true,
        ),
      ],
    );
  }
}

/// Slide 3: what Explore and the map hold.
class _CivicIllustration extends StatelessWidget {
  const _CivicIllustration();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _CivicRow(
          icon: Icons.groups_outlined,
          title: tr('Political Parties'),
          detail: tr('Leaders, ideas and seats'),
        ),
        _Divider(),
        _CivicRow(
          icon: Icons.badge_outlined,
          title: tr('Candidates'),
          detail: tr('Assets, cases and education, as declared'),
        ),
        _Divider(),
        _CivicRow(
          icon: Icons.map_outlined,
          title: tr('Election map'),
          detail: tr('Results across every state'),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final String label;
  final String detail;
  final String sources;
  final bool filled;
  final bool last;
  const _Step({
    required this.label,
    required this.detail,
    required this.sources,
    this.filled = false,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled || last ? c.accent : Colors.transparent,
            border: Border.all(color: c.accent, width: 2),
          ),
          child: last ? Icon(Icons.circle, size: 8, color: c.onAccent) : null,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.publicSans(
                  color: c.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                detail,
                style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 13),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            sources,
            style: GoogleFonts.publicSans(
              color: c.ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// The connecting line between two timeline steps.
class _Rail extends StatelessWidget {
  const _Rail();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 10),
    child: Container(
      width: 2,
      height: 20,
      color: civicColors(context).accent.withValues(alpha: 0.5),
    ),
  );
}

class _CivicRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  const _CivicRow({
    required this.icon,
    required this.title,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: c.accent, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.publicSans(
                    color: c.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: civicColors(context).border);
}

/// A placeholder line of text in an illustration.
class _Line extends StatelessWidget {
  final double widthFactor;
  const _Line({required this.widthFactor});

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: widthFactor,
    child: Container(
      height: 9,
      decoration: BoxDecoration(
        color: civicColors(context).surface2,
        borderRadius: BorderRadius.circular(5),
      ),
    ),
  );
}
