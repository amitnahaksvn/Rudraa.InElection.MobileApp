import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/script_fonts.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../../parties/presentation/pages/party_list_page.dart';
import '../data/election_parties.dart';
import '../data/pulse_event.dart';
import 'election_results_page.dart';
import 'seat_views.dart';

const _ground = Color(0xFF03121F);
const _panel = Color(0xFF0A2132);
const _edge = Color(0xFF1B3A52);
const _soft = Color(0xFFA9BCD0);
const _cyan = Color(0xFF3FC8F4);

TextStyle _sans(
  double size, {
  Color color = Colors.white,
  FontWeight weight = FontWeight.w500,
  double height = 1.3,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

/// A rounded, outlined, tappable box.
Widget _box({
  required Widget child,
  required VoidCallback? onTap,
  Color color = _panel,
  Color edge = _edge,
  double radius = 14,
  double edgeWidth = 1.3,
  EdgeInsets padding = EdgeInsets.zero,
}) => Material(
  color: color,
  clipBehavior: Clip.antiAlias,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
    side: BorderSide(color: edge, width: edgeWidth),
  ),
  child: InkWell(
    onTap: onTap,
    child: Padding(padding: padding, child: child),
  ),
);

/// The one template for every state's election, laid out as its design is
/// drawn, in the design's own units. It fills the screen without scrolling:
/// spare height goes to the stories and the information cards, and a short
/// screen shrinks the whole page together.
///
/// All it says of the election is the server's: a figure it does not have shows
/// as a dash.
class StateElectionPage extends StatelessWidget {
  final PulseEvent event;

  const StateElectionPage({super.key, required this.event});

  /// The design's width, and the least height all of it needs.
  static const double _width = 853;
  static const double _height = 1320;

  /// The side margin of every section, and the space between two of them.
  static const double _margin = 24, _gap = 22;

  void _soon(BuildContext context) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('Coming soon')));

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

  void _story(BuildContext context) => showStoryTimeline(context, _article);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _ground,
    body: Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.viewPaddingOf(context).top,
        // Clear of the menu's raised middle button.
        bottom: 22,
      ),
      child: LayoutBuilder(
        builder: (context, room) {
          final scale = math.min(
            room.maxWidth / _width,
            room.maxHeight / _height,
          );
          return FittedBox(
            child: SizedBox(
              width: room.maxWidth / scale,
              height: room.maxHeight / scale,
              // The design fixes every size, so text size is not applied twice.
              child: MediaQuery.withNoTextScaling(
                child: Material(
                  type: MaterialType.transparency,
                  child: _page(context),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _page(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _hero(context),
      _stats(context),
      const SizedBox(height: _gap),
      _tabs(context),
      const SizedBox(height: _gap),
      _heading('Key Stories', link: 'See all →', onLink: () => _story(context)),
      Expanded(flex: 400, child: _KeyStories(incidentId: event.incidentId)),
      const SizedBox(height: _gap),
      _heading('Explore Election Information'),
      Expanded(flex: 320, child: _explore(context)),
      const SizedBox(height: _gap),
      _heading(
        'Important Milestones',
        link: 'View full timeline →',
        onLink: () => _story(context),
      ),
      if (event.election.milestones.isNotEmpty) _milestones(),
    ],
  );

  Widget _hero(BuildContext context) => SizedBox(
    height: 224,
    child: Stack(
      children: [
        Positioned(
          right: 0,
          top: 0,
          width: 398,
          height: 224,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              colors: [Colors.transparent, Colors.white],
              stops: [0, 0.35],
            ).createShader(r),
            child: event.imageUrl == null
                ? Image.asset(event.fallbackImage, fit: BoxFit.cover)
                : Image.network(
                    event.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox(),
                  ),
          ),
        ),
        if (event.imageCredit case final credit?)
          Positioned(
            right: 8,
            bottom: 2,
            width: 390,
            child: Text(
              credit,
              maxLines: 1,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: _sans(12, color: Colors.white70),
            ),
          ),
        Positioned(
          left: 14,
          top: 4,
          width: 600,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).pop(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                iconSize: 32,
                color: Colors.white,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.lora(
                        color: Colors.white,
                        fontSize: 37,
                        fontWeight: FontWeight.w700,
                        height: 1.16,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      event.election.description ?? '',
                      maxLines: 2,
                      style: _sans(19, color: const Color(0xFFD5E2EE)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // The app's own follow bell, in its dark colours, on a solid disc with a
        // bright rim so it stands out from any photograph.
        Positioned(
          right: _margin,
          top: 8,
          width: 96,
          height: 96,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _ground,
              border: Border.all(color: _cyan, width: 4),
              boxShadow: const [
                BoxShadow(color: Color(0xB3000000), blurRadius: 18),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: FittedBox(
                child: Theme(
                  data: ThemeData(brightness: Brightness.dark),
                  child: FollowStoryButton(article: _article),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _stats(BuildContext context) {
    Widget stat(
      IconData icon,
      Color color,
      String label,
      String value, {
      VoidCallback? onTap,
    }) => Expanded(
      child: _box(
        onTap: onTap,
        color: const Color(0xE60A2132),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(label, maxLines: 1, style: _sans(18, color: _soft)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: _sans(26, weight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
    final election = event.election;
    return SizedBox(
      height: 126,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _margin),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            stat(
              Icons.calendar_month_rounded,
              const Color(0xFF8C9BFF),
              // The announced date takes over from the estimate.
              event.start == null ? 'Expected' : 'Date',
              event.start == null ? election.expectedLabel ?? '—' : event.when,
              onTap: () => _soon(context),
            ),
            stat(
              Icons.location_on_outlined,
              const Color(0xFF4FE3A8),
              'Seats',
              '${event.seats ?? '—'}',
              onTap: () => _openSeats(context),
            ),
            stat(
              Icons.groups_rounded,
              const Color(0xFFB69CFF),
              'Voters',
              election.voters ?? '—',
            ),
            stat(
              Icons.bar_chart_rounded,
              _soft,
              '${election.lastResultYear ?? 'Last'} Result',
              election.lastResult ?? '—',
              onTap: () => _openResults(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs(BuildContext context) => Container(
    height: 82,
    margin: const EdgeInsets.symmetric(horizontal: _margin),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _edge),
    ),
    child: Row(
      children: [
        for (final (i, (icon, label, flex)) in const [
          (Icons.grid_view_rounded, 'Overview', 116),
          (Icons.newspaper_rounded, 'Latest', 102),
          (Icons.schedule_rounded, 'Timeline', 102),
          (Icons.map_rounded, 'Constituencies', 154),
          (Icons.flag_rounded, 'Parties', 108),
          (Icons.description_rounded, 'Manifesto', 120),
        ].indexed)
          Expanded(
            flex: flex,
            child: InkWell(
              onTap: () => switch (label) {
                'Overview' => null,
                'Latest' || 'Timeline' => _story(context),
                'Parties' => _openParties(context),
                'Constituencies' => _openSeats(context),
                _ => _soon(context),
              },
              child: Container(
                decoration: i == 0
                    ? BoxDecoration(
                        color: const Color(0xFF0A3A63),
                        borderRadius: BorderRadius.circular(13),
                        border: const Border(
                          bottom: BorderSide(color: _cyan, width: 3),
                        ),
                      )
                    : null,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 30, color: i == 0 ? _cyan : _soft),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: _sans(
                        18,
                        color: i == 0 ? Colors.white : _soft,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _heading(String text, {String? link, VoidCallback? onLink}) => Padding(
    padding: const EdgeInsets.fromLTRB(_margin, 0, _margin - 6, 14),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: _sans(26, weight: FontWeight.w800)),
        ),
        if (link != null)
          InkWell(
            onTap: onLink,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                link,
                style: _sans(17, color: _cyan, weight: FontWeight.w600),
              ),
            ),
          ),
      ],
    ),
  );

  /// An icon in a coloured square, a title with two lines under it, a chevron.
  Widget _link(
    BuildContext context,
    IconData icon,
    Color color,
    String title,
    String detail, {
    VoidCallback? onTap,
  }) => _box(
    onTap: onTap ?? () => _soon(context),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      children: [
        Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            icon,
            size: 36,
            color: Color.lerp(color, Colors.white, 0.55),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(title, style: _sans(22, weight: FontWeight.w700)),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(detail, style: _sans(18, color: _soft)),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: _soft, size: 28),
      ],
    ),
  );

  Widget _explore(BuildContext context) {
    final cards = [
      _link(
        context,
        Icons.calendar_month_rounded,
        const Color(0xFFD6457A),
        'Election Timeline',
        'From announcement to results',
        onTap: () => _story(context),
      ),
      _link(
        context,
        Icons.map_rounded,
        const Color(0xFF14A877),
        'Constituencies',
        event.seats == null
            ? 'Maps and past results'
            : '${event.seats} seats, maps, past results',
        onTap: () => _openSeats(context),
      ),
      _link(
        context,
        Icons.flag_rounded,
        const Color(0xFFD2582A),
        'Political Parties',
        event.election.partyCodes.isEmpty
            ? 'State units and alliances'
            : '${event.election.partyCodes.length} parties',
        onTap: () => _openParties(context),
      ),
      _link(
        context,
        Icons.description_rounded,
        const Color(0xFFB98A1E),
        'Manifestos',
        'Compare promises and issues',
      ),
      _link(
        context,
        Icons.bar_chart_rounded,
        const Color(0xFF1767D2),
        'Past Results',
        event.election.pastResultYears.isEmpty
            ? 'Seat-wise data'
            : event.election.pastResultYears.join(', '),
        onTap: () => _openResults(context),
      ),
      _link(
        context,
        Icons.notifications_none_rounded,
        const Color(0xFF7B4DD8),
        'Follow a Constituency',
        'Updates on your seat',
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: Column(
        spacing: 14,
        children: [
          for (var row = 0; row < cards.length; row += 2)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  for (final card in cards.skip(row).take(2))
                    Expanded(child: card),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _milestones() {
    final steps = event.election.milestones;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin - 12),
      child: Stack(
        children: [
          const Positioned(
            left: 12,
            right: 12,
            top: 15,
            child: Divider(height: 2, thickness: 1.5, color: _edge),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final step in steps)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: step.done ? _cyan : _ground,
                          border: Border.all(
                            color: step.done ? _cyan : _soft,
                            width: 2,
                          ),
                        ),
                        child: step.done
                            ? const Icon(Icons.check, size: 20, color: _ground)
                            : null,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 44,
                        child: Text(
                          step.name,
                          textAlign: TextAlign.center,
                          style: _sans(
                            18,
                            color: step.done ? _cyan : Colors.white,
                            weight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(step.date, style: _sans(17, color: _soft)),
                    ],
                  ),
                ),
            ],
          ),
        ],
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
      if (snapshot.connectionState != ConnectionState.done) {
        return const _StorySkeletons();
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: _retry,
            child: Text(
              'Could not load the stories. Try again',
              style: _sans(18, color: _cyan),
            ),
          ),
        );
      }
      final stories = snapshot.requireData;
      if (stories.isEmpty) {
        return Center(
          child: Text('No key stories yet', style: _sans(18, color: _soft)),
        );
      }
      return ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: stories.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(right: 14),
          child: SizedBox(width: 270, child: _card(context, stories, index)),
        ),
      );
    },
  );

  Widget _card(BuildContext context, List<NewsArticle> stories, int index) {
    final story = stories[index];
    final image = story.thumbnailUrl ?? story.imageUrl;
    const blank = ColoredBox(
      color: Color(0xFF10304A),
      child: Center(
        child: Icon(Icons.newspaper_rounded, color: _soft, size: 48),
      ),
    );
    final at = story.displayTime;
    return _box(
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
                : Image.network(
                    image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => blank,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 84,
                  child: Text(
                    story.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(21, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  [
                    if (story.source.isNotEmpty) story.source,
                    if (at != null) DateFormat('d MMM').format(at.toLocal()),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(18, color: _soft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty story cards, gently pulsing, while the stories load.
class _StorySkeletons extends StatefulWidget {
  const _StorySkeletons();

  @override
  State<_StorySkeletons> createState() => _StorySkeletonsState();
}

class _StorySkeletonsState extends State<_StorySkeletons>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  static Widget _bar(double width) => Container(
    width: width,
    height: 16,
    margin: const EdgeInsets.only(top: 12),
    decoration: BoxDecoration(
      color: _edge,
      borderRadius: BorderRadius.circular(6),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading stories',
    child: FadeTransition(
      opacity: _pulse,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: 4,
        itemBuilder: (context, _) => Container(
          width: 270,
          margin: const EdgeInsets.only(right: 14),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: ColoredBox(
                  color: Color(0xFF10304A),
                  child: SizedBox.expand(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [_bar(220), _bar(180), _bar(100)],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
