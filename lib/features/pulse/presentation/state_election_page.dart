import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/widgets/destination_art.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../../parties/presentation/pages/party_list_page.dart';
import '../data/election_parties.dart';
import '../data/pulse_event.dart';
import 'election_outlook_pages.dart';
import 'election_results_page.dart';
import 'seat_views.dart';

TextStyle _sans(
  double size, {
  required Color color,
  FontWeight weight = FontWeight.w500,
  double height = 1.3,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

/// A rounded, outlined surface, tappable when [onTap] is given.
Widget _card(AppColorScheme c, {required Widget child, VoidCallback? onTap}) =>
    Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: c.border, width: 1.5),
      ),
      child: onTap == null ? child : InkWell(onTap: onTap, child: child),
    );

/// A way further in, drawn as the Elections tab draws its tiles: an edge and a
/// light in its own colours, with its icon faint in the corner.
Widget _tile(
  AppColorScheme c, {
  required List<Color> tint,
  required IconData icon,
  required VoidCallback onTap,
  required Widget child,
}) => Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(32),
    gradient: LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [tint.last.withValues(alpha: 0.85), c.border, c.border],
    ),
  ),
  padding: const EdgeInsets.all(2.4),
  child: Material(
    color: c.surface,
    borderRadius: BorderRadius.circular(29.6),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CardGlow(tint.last),
          CardWatermark(icon: icon, color: tint.last, size: 150),
          child,
        ],
      ),
    ),
  ),
);

/// The one template for every state's election, in light and dark. It is laid
/// out on a fixed width and fills the screen without scrolling: spare height
/// goes to the stories, and a short screen shrinks the whole page together.
///
/// All it says of the election is the server's: a figure it does not have shows
/// as a dash.
class StateElectionPage extends StatelessWidget {
  final PulseEvent event;

  const StateElectionPage({super.key, required this.event});

  /// The layout's width, and the least height all of it needs.
  static const double _width = 853;
  static const double _height = 1440;

  /// The side margin of every section, and the space between two of them.
  static const double _margin = 32, _gap = 26;

  /// The whole story, as an article, for its timeline and for following it.
  NewsArticle get _article => NewsArticle(
    id: '',
    incidentId: event.incidentId,
    incidentName: event.name,
    title: event.name,
    summary: event.tagline ?? '',
    source: '',
    url: '',
    category: 'News',
    imageUrl: event.imageUrl,
  );

  void _openParties(BuildContext context) {
    final parties = ElectionParties(
      event.election.partyCodes,
      resultsUrl: event.election.resultsUrl,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PartyListPage(repository: parties, history: parties.history),
      ),
    );
  }

  void _openSeats(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SeatsPage(
        title: '${event.title.replaceFirst(' Assembly Election', '')} seats',
        resultsUrl: event.election.resultsUrl,
      ),
    ),
  );

  void _openResults(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ElectionResultsPage(
        title: '${event.title.replaceFirst(' Assembly Election', '')} results',
        url: event.election.resultsUrl,
      ),
    ),
  );

  void _openOutlook(BuildContext context, {required bool polls}) {
    final state = event.title.replaceFirst(' Assembly Election', '');
    final url = event.election.resultsUrl;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => polls
            ? PollsPage(
                title: '$state Polls',
                url: url,
                photo: event.imageUrl,
                expected: event.election.expectedLabel,
                fallback: event.fallbackImage,
                article: _article,
              )
            : ManifestosPage(
                title: '$state manifestos',
                url: url,
                photo: event.imageUrl,
                expected: event.election.expectedLabel,
                fallback: event.fallbackImage,
              ),
      ),
    );
  }

  void _story(BuildContext context) => showStoryTimeline(context, _article);

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final inset = MediaQuery.viewPaddingOf(context).top;
    // The photograph runs under the status bar, so its icons stay light.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.bg,
        body: Padding(
          // Clear of the menu's raised middle button.
          padding: const EdgeInsets.only(bottom: 22),
          child: LayoutBuilder(
            builder: (context, room) {
              final scale = math.min(
                room.maxWidth / _width,
                (room.maxHeight - inset) / _height,
              );
              return FittedBox(
                child: SizedBox(
                  width: room.maxWidth / scale,
                  height: room.maxHeight / scale,
                  // The layout fixes every size, so text size is not applied
                  // twice.
                  child: MediaQuery.withNoTextScaling(
                    child: Material(
                      type: MaterialType.transparency,
                      child: _page(context, c, inset / scale),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, AppColorScheme c, double inset) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _hero(context, c, inset),
      const SizedBox(height: _gap),
      _heading(c, 'Key Stories'),
      Expanded(child: _KeyStories(incidentId: event.incidentId)),
      const SizedBox(height: _gap),
      _heading(c, 'Explore'),
      _explore(context, c),
      const SizedBox(height: 16),
      _outlook(context, c),
      const SizedBox(height: _gap),
      _heading(
        c,
        'Milestones',
        link: 'Full timeline',
        onLink: () => _story(context),
      ),
      if (event.election.milestones.isNotEmpty) _milestones(c),
    ],
  );

  /// The photograph across the whole width, with the state's name over its
  /// foot. It is darkened in both themes, so what lies on it is always white.
  Widget _hero(BuildContext context, AppColorScheme c, double inset) {
    Widget fallback(BuildContext _) =>
        Image.asset(event.fallbackImage, fit: BoxFit.cover);
    // "Goa" over "Assembly Election 2027", so a long name never breaks badly.
    final at = event.name.indexOf(' Assembly Election');
    final name = at < 0 ? event.name : event.name.substring(0, at);
    final kind = at < 0 ? null : event.name.substring(at + 1);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: SizedBox(
        height: 330 + inset,
        child: Stack(
          fit: StackFit.expand,
          children: [
            event.imageUrl == null
                ? fallback(context)
                : LoadingPhoto(
                    url: event.imageUrl!,
                    fit: BoxFit.cover,
                    ground: c.surface2,
                    errorBuilder: fallback,
                  ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x99000F18),
                    Color(0x00000F18),
                    Color(0x00000F18),
                    Color(0xE6000F18),
                  ],
                  stops: [0, 0.35, 0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: _margin,
              right: _margin,
              top: inset + 8,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _onPhoto(
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                      iconSize: 36,
                      color: Colors.white,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                  _onPhoto(
                    FittedBox(
                      child: Theme(
                        data: ThemeData(brightness: Brightness.dark),
                        child: FollowStoryButton(article: _article),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: _margin,
              right: _margin,
              bottom: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      name,
                      maxLines: 1,
                      style: GoogleFonts.lora(
                        color: Colors.white,
                        fontSize: 64,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                  ),
                  Text(
                    [
                      ?kind,
                      // Only an announced date: the estimate is left to the
                      // milestones.
                      if (event.start != null) event.when,
                      if (event.election.voters case final voters?)
                        '$voters voters',
                    ].join('  ·  '),
                    style: _sans(
                      26,
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A dark disc that keeps a button readable on any photograph.
  Widget _onPhoto(Widget child) => Container(
    width: 90,
    height: 90,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0x8C000F18),
    ),
    child: child,
  );

  Widget _heading(
    AppColorScheme c,
    String text, {
    String? link,
    VoidCallback? onLink,
  }) => SizedBox(
    height: 56,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              text,
              style: _sans(32, color: c.ink, weight: FontWeight.w800),
            ),
          ),
          if (link != null)
            InkWell(
              onTap: onLink,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  link,
                  style: _sans(24, color: c.accent, weight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// The three ways further in, each headed by its own figure.
  Widget _explore(BuildContext context, AppColorScheme c) {
    final election = event.election;
    final parties = election.partyCodes.length;
    final tiles = [
      (
        Icons.map_outlined,
        '${event.seats ?? '—'}',
        'Seats',
        'Constituencies',
        const [Color(0xFF3B82F6), Color(0xFF8B5CF6)],
        () => _openSeats(context),
      ),
      (
        Icons.flag_outlined,
        parties == 0 ? '—' : '$parties',
        'In the contest',
        'Parties',
        const [Color(0xFFEC4899), Color(0xFFF97316)],
        () => _openParties(context),
      ),
      (
        Icons.bar_chart_rounded,
        election.lastResult ?? '—',
        'Won in ${election.lastResultYear ?? 'the last election'}',
        'Past Results',
        const [Color(0xFF14B8A6), Color(0xFF22C55E)],
        () => _openResults(context),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: SizedBox(
        height: 232,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            for (final (icon, figure, caption, title, tint, open) in tiles)
              Expanded(
                child: _tile(
                  c,
                  tint: tint,
                  icon: icon,
                  onTap: open,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconBadge(icon: icon, tint: tint, size: 68),
                        const Spacer(),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            figure,
                            style: _sans(
                              40,
                              color: c.ink,
                              weight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            caption,
                            style: _sans(21, color: c.inkSoft),
                          ),
                        ),
                        const SizedBox(height: 10),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Text(
                                title,
                                style: _sans(
                                  23,
                                  color: c.accent,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                size: 28,
                                color: c.accent,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// What is promised and what is forecast for the coming vote.
  Widget _outlook(BuildContext context, AppColorScheme c) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _margin),
    child: SizedBox(
      height: 108,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          for (final (icon, title, detail, polls, tint) in const [
            (
              Icons.description_rounded,
              'Manifestos',
              'Party promises',
              false,
              [Color(0xFF8B5CF6), Color(0xFFEC4899)],
            ),
            (
              Icons.poll_rounded,
              'Polls',
              'Opinion and exit',
              true,
              [Color(0xFFF59E0B), Color(0xFFF97316)],
            ),
          ])
            Expanded(
              child: _tile(
                c,
                tint: tint,
                icon: icon,
                onTap: () => _openOutlook(context, polls: polls),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      IconBadge(icon: icon, tint: tint, size: 62),
                      const SizedBox(width: 18),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: _sans(
                                  26,
                                  color: c.ink,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              Text(detail, style: _sans(21, color: c.inkSoft)),
                            ],
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 30, color: c.inkFaint),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _milestones(AppColorScheme c) {
    final steps = event.election.milestones;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin - 16),
      child: SizedBox(
        height: 160,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, step) in steps.indexed)
              Expanded(
                child: Column(
                  children: [
                    // The line runs from the first dot to the last.
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 2,
                            color: i == 0 ? null : c.border,
                          ),
                        ),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: step.done ? c.accent : c.surface,
                            border: Border.all(
                              color: step.done ? c.accent : c.inkFaint,
                              width: 2.5,
                            ),
                          ),
                          child: step.done
                              ? Icon(Icons.check, size: 20, color: c.onAccent)
                              : null,
                        ),
                        Expanded(
                          child: Container(
                            height: 2,
                            color: i == steps.length - 1 ? null : c.border,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 52,
                            child: Text(
                              step.name,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: _sans(
                                21,
                                color: c.ink,
                                weight: FontWeight.w700,
                                height: 1.15,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            step.date,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: _sans(20, color: c.inkSoft, height: 1.2),
                          ),
                        ],
                      ),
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

/// The story's critical, high-impact and good-news developments, newest first.
/// A tap opens the article, with the rest a swipe either side.
class _KeyStories extends StatefulWidget {
  final String incidentId;

  const _KeyStories({required this.incidentId});

  @override
  State<_KeyStories> createState() => _KeyStoriesState();
}

class _KeyStoriesState extends State<_KeyStories> {
  late Future<List<NewsArticle>> _stories = PulseEvent.keyStories(
    widget.incidentId,
  );

  void _retry() => setState(() {
    _stories = PulseEvent.keyStories(widget.incidentId);
  });

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _stories,
    builder: (context, snapshot) {
      final c = civicColors(context);
      if (snapshot.connectionState != ConnectionState.done) {
        return const _StorySkeletons();
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: _retry,
            child: Text(
              'Could not load the stories. Try again',
              style: _sans(24, color: c.accent),
            ),
          ),
        );
      }
      final stories = snapshot.requireData;
      if (stories.isEmpty) {
        return Center(
          child: Text('No key stories yet', style: _sans(24, color: c.inkSoft)),
        );
      }
      return ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        itemCount: stories.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(right: 18),
          child: SizedBox(width: 340, child: _story(context, stories, index)),
        ),
      );
    },
  );

  Widget _story(BuildContext context, List<NewsArticle> stories, int index) {
    final c = civicColors(context);
    final story = stories[index];
    final image = story.imageUrl ?? story.thumbnailUrl;
    final blank = ColoredBox(
      color: c.surface2,
      child: Center(
        child: Icon(Icons.newspaper_rounded, color: c.inkFaint, size: 48),
      ),
    );
    final at = story.displayTime;
    return _card(
      c,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StoryPagerPage(
            events: stories,
            initialIndex: index,
            incidentId: widget.incidentId,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: image == null
                ? blank
                : LoadingPhoto(
                    url: image,
                    previewUrl: story.thumbnailUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 800,
                    ground: c.surface2,
                    errorBuilder: (_) => blank,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 100,
                  child: Text(
                    story.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      25,
                      color: c.ink,
                      weight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    if (story.source.isNotEmpty) story.source,
                    if (at != null) DateFormat('d MMM').format(at.toLocal()),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(21, color: c.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty story cards, with the feed's light passing over them, while the
/// stories load.
class _StorySkeletons extends StatelessWidget {
  const _StorySkeletons();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading stories',
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 32),
      itemCount: 3,
      itemBuilder: (context, _) => Container(
        width: 340,
        margin: const EdgeInsets.only(right: 18),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
        child: PhotoLoading(ground: civicColors(context).surface2),
      ),
    ),
  );
}
