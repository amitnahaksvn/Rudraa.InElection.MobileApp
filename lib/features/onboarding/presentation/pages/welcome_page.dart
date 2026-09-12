import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../news/presentation/pages/news_feed_page.dart';

/// First-run introduction. Reading never depends on creating an account.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _pager = PageController();
  int _index = 0;
  bool _finishing = false;
  static const _teal = Color(0xFF60E5D9);
  static const _slides = [
    (
      title: 'A clearer view.\nOne story at a time.',
      body:
          'Discover the news shaping India. Swipe up for the next article, or open a story to read more.',
      icon: Icons.swipe_up_rounded,
    ),
    (
      title: 'Every story\nhas a beginning.',
      body:
          'An incident starts a story. Events are the updates that follow. Open “Story so far” to see how it all connects.',
      icon: Icons.timeline_rounded,
    ),
    (
      title: 'Read freely.\nKeep what matters.',
      body:
          'Share a story with anyone. Sign in only when you want to like an article or save it for later.',
      icon: Icons.bookmarks_outlined,
    ),
  ];

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await OnboardingStorage.completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const NewsFeedPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF091314),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 12, 0),
              child: Row(
                children: [
                  const Icon(Icons.circle, size: 12, color: _teal),
                  const SizedBox(width: 8),
                  Text(
                    'InElection',
                    style: GoogleFonts.publicSans(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _finishing ? null : _finish,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: Colors.white70),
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
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF132B2B),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: const Color(0xFF28504E),
                                  ),
                                ),
                                child: index == 1
                                    ? const Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _JourneyStep(
                                            label: 'Incident',
                                            detail: 'The story begins',
                                            first: true,
                                          ),
                                          Padding(
                                            padding: EdgeInsets.only(left: 11),
                                            child: SizedBox(
                                              height: 24,
                                              child: VerticalDivider(
                                                color: _teal,
                                                width: 1,
                                              ),
                                            ),
                                          ),
                                          _JourneyStep(
                                            label: 'Event',
                                            detail: 'A new development',
                                          ),
                                          Padding(
                                            padding: EdgeInsets.only(left: 11),
                                            child: SizedBox(
                                              height: 24,
                                              child: VerticalDivider(
                                                color: _teal,
                                                width: 1,
                                              ),
                                            ),
                                          ),
                                          _JourneyStep(
                                            label: 'Event',
                                            detail: 'The story continues',
                                          ),
                                        ],
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            slide.icon,
                                            color: _teal,
                                            size: 48,
                                          ),
                                          const SizedBox(height: 24),
                                          Text(
                                            index == 0
                                                ? 'The news. With context.'
                                                : 'Your next great read.',
                                            style: GoogleFonts.lora(
                                              color: Colors.white,
                                              fontSize: 25,
                                            ),
                                          ),
                                          const SizedBox(height: 18),
                                          Row(
                                            children: [
                                              Icon(
                                                index == 0
                                                    ? Icons.keyboard_arrow_up
                                                    : Icons.ios_share,
                                                color: _teal,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                index == 0
                                                    ? 'Swipe to discover'
                                                    : 'Share · Like · Save',
                                                style: const TextStyle(
                                                  color: Colors.white70,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                              ),
                              const SizedBox(height: 36),
                              Text(
                                slide.title,
                                style: GoogleFonts.lora(
                                  color: Colors.white,
                                  fontSize: 33,
                                  height: 1.16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                slide.body,
                                style: GoogleFonts.publicSans(
                                  color: const Color(0xFFBECFCD),
                                  fontSize: 16,
                                  height: 1.6,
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
                    label: 'Introduction ${_index + 1} of 3',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        3,
                        (i) => Container(
                          width: i == _index ? 28 : 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: i == _index ? _teal : Colors.white24,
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
                        backgroundColor: _teal,
                        foregroundColor: const Color(0xFF092323),
                      ),
                      onPressed: _finishing
                          ? null
                          : () {
                              if (_index == 2) {
                                _finish();
                              } else if (MediaQuery.disableAnimationsOf(
                                context,
                              )) {
                                // Not `nextPage` with a zero duration: a driven
                                // scroll asserts on one, so a reader with
                                // Reduce Motion turned on could not get past
                                // the first slide.
                                _pager.jumpToPage(_index + 1);
                              } else {
                                _pager.nextPage(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                );
                              }
                            },
                      child: Text(
                        _index == 2 ? 'Start reading' : 'Next',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No account needed to explore',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JourneyStep extends StatelessWidget {
  final String label;
  final String detail;
  final bool first;
  const _JourneyStep({
    required this.label,
    required this.detail,
    this.first = false,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        first ? Icons.radio_button_checked : Icons.circle_outlined,
        color: const Color(0xFF60E5D9),
        size: 23,
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              detail,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      ),
    ],
  );
}
