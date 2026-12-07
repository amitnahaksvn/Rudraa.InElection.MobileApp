import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../data/pulse_event.dart';
import 'state_election_page.dart';

export 'state_election_page.dart';

/// What lies on a photograph keeps these in both themes.
const _night = Color(0xFF04151C);
const _nightSoft = Color(0xFFC3CEDD);
const _glow = Color(0xFF22DDEB);
const _gold = Color(0xFFF5B942);

TextStyle _sans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: 1.35,
);

TextStyle _serif(double size) =>
    GoogleFonts.lora(fontSize: size, fontWeight: FontWeight.w700, height: 1.2);

/// Opens the page made for the event's type. A type without one of its own
/// gets the plain page, so a new type still opens something.
void openPulseEvent(BuildContext context, PulseEvent event) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => switch (event.type) {
        'ParliamentSession' => ParliamentSessionPage(event: event),
        'StateElection' => StateElectionPage(event: event),
        'UnionBudget' => _EventPage(
          event: event,
          accent: civicColors(context).highlight,
          label: 'Union Budget',
        ),
        _ => _EventPage(
          event: event,
          accent: civicColors(context).accent,
          label: 'Event',
        ),
      },
    ),
  );
}

/// A parliament sitting: when it runs, day by day, and what is said of it.
class ParliamentSessionPage extends StatelessWidget {
  final PulseEvent event;

  const ParliamentSessionPage({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final start = event.start, end = event.end;
    final c = civicColors(context);
    return _EventPage(
      event: event,
      accent: c.highlight,
      label: 'Parliament Session',
      sections: [
        _Facts([
          ('Starts', start == null ? 'TBA' : DateFormat('MMM d').format(start)),
          ('Ends', end == null ? 'TBA' : DateFormat('MMM d').format(end)),
          (
            'Days',
            start == null || end == null
                ? 'TBA'
                : '${DateUtils.dateOnly(end).difference(start).inDays + 1}',
          ),
        ], c.highlight),
        if (start != null && end != null) ...[
          const _Heading('Session calendar'),
          _Calendar(start: start, end: end),
        ],
      ],
    );
  }
}

/// What every type's page shares: the picture and name, its own sections, and
/// the latest developments.
class _EventPage extends StatefulWidget {
  final PulseEvent event;
  final Color accent;
  final String label;
  final List<Widget> sections;

  const _EventPage({
    required this.event,
    required this.accent,
    required this.label,
    this.sections = const [],
  });

  @override
  State<_EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<_EventPage> {
  AppColorScheme get c => civicColors(context);

  late final Future<List<NewsArticle>> _news = PulseEvent.news(
    widget.event.incidentId,
  );

  PulseEvent get event => widget.event;

  void _story() => showStoryTimeline(
    context,
    NewsArticle(
      id: event.incidentId,
      incidentId: event.incidentId,
      incidentName: event.name,
      title: event.name,
      summary: event.tagline ?? '',
      source: '',
      url: '',
      category: 'News',
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: c.bg,
    body: ListView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewPaddingOf(context).bottom + 24,
      ),
      children: [
        _hero(context),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...widget.sections,
              const _Heading('Latest developments'),
              _latest(),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _story,
                style: FilledButton.styleFrom(
                  backgroundColor: widget.accent,
                  foregroundColor: c.onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: const Icon(Icons.timeline_rounded),
                label: Text(
                  'Full story so far · ${event.developments} updates',
                  style: _sans(13, color: c.onAccent, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _hero(BuildContext context) {
    final fallback = event.fallbackImage;
    final url = event.imageUrl;
    final top = MediaQuery.viewPaddingOf(context).top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: Stack(
        children: [
          Positioned.fill(
            child: url == null
                ? Image.asset(fallback, fit: BoxFit.cover)
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Image.asset(fallback, fit: BoxFit.cover),
                  ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x6604151C), Color(0x8004151C), _night],
                  stops: [0, 0.5, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, top + 6, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0x99000000),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(height: 80),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _chip(widget.label, _gold),
                    _chip(event.status, _glow),
                    if (_countdown case final days?) _chip(days, _gold),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  event.title,
                  style: _serif(27).copyWith(color: Colors.white),
                ),
                if (event.tagline case final line?) ...[
                  const SizedBox(height: 4),
                  Text(line, style: _sans(13.5, color: _nightSoft)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "14 days to go", where the first day is known and still ahead.
  String? get _countdown {
    final start = event.start;
    if (start == null) return null;
    final today = DateUtils.dateOnly(DateTime.now());
    final days = (start.difference(today).inHours / 24).round();
    return days < 1 ? null : '$days ${days == 1 ? 'day' : 'days'} to go';
  }

  Widget _chip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: _night.withValues(alpha: 0.8),
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: _sans(11, color: color, weight: FontWeight.w700),
    ),
  );

  Widget _latest() => FutureBuilder<List<NewsArticle>>(
    future: _news,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final items = (snapshot.data ?? const <NewsArticle>[]).take(5).toList();
      if (items.isEmpty) {
        return _Card(
          child: Text(
            snapshot.hasError
                ? 'The developments could not be loaded.'
                : 'No developments to show yet.',
            style: _sans(12.5, color: c.inkSoft),
          ),
        );
      }
      return _Card(
        child: Column(
          children: [
            for (final (i, article) in items.indexed) ...[
              if (i > 0) Divider(color: c.border, height: 18),
              InkWell(
                onTap: _story,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Icon(Icons.circle, size: 8, color: widget.accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            article.title,
                            style: _sans(13, weight: FontWeight.w600),
                          ),
                          if (article.displayTime case final at?)
                            Text(
                              DateFormat('MMM d').format(at.toLocal()),
                              style: _sans(11, color: c.inkSoft),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 0, 8),
    child: Text(text, style: _serif(17)),
  );
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: civicColors(context).surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: civicColors(context).border),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// A row of the few figures that matter.
class _Facts extends StatelessWidget {
  final List<(String, String)> facts;
  final Color color;

  const _Facts(this.facts, this.color);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      spacing: 10,
      children: [
        for (final (label, value) in facts)
          Expanded(
            child: _Card(
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: _sans(20, color: color, weight: FontWeight.w800),
                    ),
                  ),
                  Text(
                    label,
                    style: _sans(11, color: civicColors(context).inkSoft),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// The session's days, with the days off dimmed.
class _Calendar extends StatelessWidget {
  final DateTime start, end;

  const _Calendar({required this.start, required this.end});

  /// Weekends and Christmas, when Parliament does not sit.
  static bool _off(DateTime day) =>
      day.weekday > 5 || (day.month == 12 && day.day == 25);

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final c = civicColors(context);
    return _Card(
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (
            var day = start;
            !day.isAfter(end);
            day = DateTime(day.year, day.month, day.day + 1)
          )
            Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: day == today
                    ? c.highlight.withValues(alpha: 0.3)
                    : c.ink.withValues(alpha: _off(day) ? 0.02 : 0.07),
                border: Border.all(
                  color: _off(day)
                      ? c.border
                      : c.highlight.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    DateFormat('E').format(day),
                    style: _sans(10, color: c.inkSoft),
                  ),
                  Text(
                    '${day.day}',
                    style: _sans(
                      16,
                      color: _off(day) ? c.inkFaint : c.ink,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
