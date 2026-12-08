import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/branding/app_brand.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../news/presentation/pages/news_feed_page.dart';
import '../../../news/presentation/widgets/immersive_article_view.dart';
import '../../../../core/localization/app_localizations.dart';

/// First-run introduction. Reading never depends on creating an account.
///
/// Two slides: the feed and its four tabs, and the daily and weekly summaries
/// with the story timeline behind each article. The alerts that bring the news
/// to the reader are the onboarding flow's next step, where they are chosen. It
/// follows the device's light or dark appearance, with a soft teal glow at the
/// top.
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
      title: tr('Every story,\nin a swipe.'),
      body: tr(
        'Short, clear summaries of the news that matters. Swipe up for the next story, and switch between For You, Following, Good News and Top Stories.',
      ),
    ),
    (
      title: tr('Catch up\nin minutes.'),
      body: tr(
        'The day in one read each evening, and the week on Sunday. Tap “Story so far” to follow any story from where it began.',
      ),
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
                                    _ => const _SummaryIllustration(),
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
                      label: trf('Introduction {n} of {total}', {
                        'n': '${_index + 1}',
                        'total': '${_slides.length}',
                      }),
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

/// Slide 1: the feed as it looks, in miniature: the tabs over a photograph, a
/// badge on it, the story's panel rising from below, and the swipe that brings
/// the next story.
class _FeedIllustration extends StatelessWidget {
  const _FeedIllustration();

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    Widget tab(String label, {bool selected = false}) => Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.publicSans(
              color: Colors.white.withValues(alpha: selected ? 1 : 0.8),
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              shadows: const [Shadow(color: Color(0x99000000), blurRadius: 4)],
            ),
          ),
          const SizedBox(height: 3),
          Container(
            height: 2.5,
            width: selected ? 20 : 0,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
    final mock = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 282,
        child: Stack(
          children: [
            // The photograph.
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF1B4965), Color(0xFF0E2A3F)],
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 70),
                    child: Icon(
                      Icons.public_rounded,
                      size: 64,
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              top: 10,
              right: 12,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    tab(tr('For You'), selected: true),
                    tab(AppLocalizations.current.t('feed.tabFollowing')),
                    tab(tr('Top Stories')),
                    tab(tr('Good News')),
                  ],
                ),
              ),
            ),
            // The badge a story carries on its photograph.
            Positioned(
              left: 12,
              bottom: 158,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF03E3E), Color(0xFFB01515)],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x80F03E3E),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 11, 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      const Icon(
                        Icons.new_releases_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      Text(
                        tr('Top Story'),
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Like, save and share.
            Positioned(
              right: 10,
              bottom: 162,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 9,
                    children: [
                      Icon(
                        Icons.thumb_up_outlined,
                        size: 14,
                        color: Colors.white,
                      ),
                      Icon(
                        Icons.bookmark_border_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      Icon(
                        Icons.ios_share_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // The story's panel.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 150,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                  ),
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  child: SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(
                            'Monsoon session opens with key bills on the agenda',
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.lora(
                            color: c.ink,
                            fontSize: 14.5,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr(
                            'Parliament meets today. Here is what is being debated and what it means for you.',
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.publicSans(
                            color: c.inkSoft,
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 6),
                        // The way into the story's history, and the comments.
                        Row(
                          children: [
                            Icon(
                              Icons.timeline_rounded,
                              color: c.accent,
                              size: 15,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  trf('Story so far · {n} developments', {
                                    'n': '8',
                                  }),
                                  maxLines: 1,
                                  style: GoogleFonts.publicSans(
                                    color: c.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            if (ImmersiveArticleView.showCommentButton) ...[
                              const SizedBox(width: 8),
                              const _MockCommentButton(size: 26),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [mock, const SizedBox(height: 10), const _SwipeCue()],
    );
  }
}

/// The swipe-up cue: a chevron that nudges upward a few times, then rests,
/// above the line that names it.
class _SwipeCue extends StatefulWidget {
  const _SwipeCue();

  @override
  State<_SwipeCue> createState() => _SwipeCueState();
}

class _SwipeCueState extends State<_SwipeCue>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_controller.isAnimating) {
      // A few nudges and then still, so the page can settle.
      _controller.repeat(reverse: true, count: 6);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              0,
              -5 * Curves.easeInOut.transform(_controller.value),
            ),
            child: child,
          ),
          child: Icon(
            Icons.keyboard_arrow_up_rounded,
            color: c.accent,
            size: 28,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            tr('Swipe up for the next story'),
            style: GoogleFonts.publicSans(
              color: c.inkSoft,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Slide 2: a summary, Daily or Weekly, with its top stories, and the "Story
/// so far" row that opens a story's history.
class _SummaryIllustration extends StatelessWidget {
  const _SummaryIllustration();

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    Widget kind(String label, {bool selected = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? c.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.publicSans(
          color: selected ? c.onAccent : c.inkSoft,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    Widget top(int rank, String headline) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            child: Text(
              '$rank',
              style: GoogleFonts.publicSans(
                color: c.onAccent,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              headline,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.publicSans(
                color: c.ink,
                fontSize: 13,
                height: 1.3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  kind(tr('Daily'), selected: true),
                  kind(tr('Weekly')),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          tr('Top stories today'),
          style: GoogleFonts.lora(
            color: c.ink,
            fontSize: 19,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        top(1, tr('Monsoon session opens with key bills on the agenda')),
        top(2, tr('New metro line opens, cutting commute times')),
        top(3, tr('Fuel prices hold steady as crude oil eases')),
        const SizedBox(height: 6),
        // The way into a story's history.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.timeline_rounded, color: c.accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    trf('Story so far · {n} developments', {'n': '8'}),
                    maxLines: 1,
                    style: GoogleFonts.publicSans(
                      color: c.accent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.accent, size: 20),
              if (ImmersiveArticleView.showCommentButton) ...[
                const SizedBox(width: 8),
                const _MockCommentButton(size: 28),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The comment button as the feed draws it: a round outline with the chat
/// bubble in it and the count on a small dot at its lower right.
class _MockCommentButton extends StatelessWidget {
  final double size;
  const _MockCommentButton({required this.size});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.accent, width: 1.5),
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: size * 0.47,
                color: c.accent,
              ),
            ),
          ),
          Positioned(
            right: -5,
            bottom: -4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                child: Center(
                  widthFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Text(
                      '12',
                      style: GoogleFonts.publicSans(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
