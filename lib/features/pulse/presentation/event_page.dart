import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../../../core/localization/app_localizations.dart';
import '../data/pulse_event.dart';
import 'pulse_briefing_pages.dart';

// The page of one major event: five swipeable briefing pages, one screen
// each — cover, the topic's own three pages, and The Story So Far — drawn
// by [PulseBriefingPages] in the dark navy and cyan design.
//
// What it shows comes from the event record and its `details` object, and
// from its news, which is folded into the pages and never replaces them.
// What the record does not hold comes from [EventBriefing], which keeps the
// app's own lasting facts on each topic. A fixture or date not yet announced is
// marked "Awaited", and a stand-in story card is labelled Illustrative.
//   venue         where it happens
//   heroImage     the picture over the cover (else the event's own image)
//   category/chip the cover badge's words
//   about         the paragraph under the name (else the tagline)
//   highlights    [{icon, value, label}]   the cover tiles
//   focus         [{icon, label}]          focus areas
//   agenda        [{date, text}]           the dates, timeline or fixtures
//   moments       [{date, text}]           what has happened
//   outcomes      [text]                   what was decided
//   participants  [{name, flag}]           countries, sides or teams
//   guests        [{name, flag}]           a summit's invited guests
//   briefing      {section: [{icon, title, text, detail, image, points, url}]}
//                 replaces a section of the app's own words (EventBriefing)
//   didYouKnow    a fact for the festival page
//   hidden        ids of stories tagged to the event that are not about it
//
// The templates ([EventLayout]) differ in which pages 2 to 4 they show.

/// summit: a summit. tour: a visit, or a type with no template of its own.
/// briefing: a government calendar (a parliament session, the Budget, the
/// census). conflict: a war. festival: a pilgrimage or gathering. sports:
/// a tournament.
enum EventLayout { summit, tour, briefing, conflict, festival, sports }

/// Which template a type uses.
EventLayout eventLayout(String? type) => switch (type) {
  'Summit' => EventLayout.summit,
  'ParliamentSession' || 'UnionBudget' || 'Briefing' => EventLayout.briefing,
  'Conflict' => EventLayout.conflict,
  'Festival' => EventLayout.festival,
  'Sports' => EventLayout.sports,
  _ => EventLayout.tour,
};

class EventPage extends StatefulWidget {
  final PulseEvent event;

  /// The template; the event's type decides where none is given.
  final EventLayout? layout;
  const EventPage({super.key, required this.event, this.layout});

  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  late PulseEvent event = widget.event;

  EventLayout get _layout => widget.layout ?? eventLayout(event.type);

  /// The event's stories, without those its record says do not belong here.
  late Future<List<NewsArticle>> _news = _loadNews();

  void _retryNews() => setState(() {
    _news = _loadNews();
  });

  Future<List<NewsArticle>> _loadNews() =>
      PulseEvent.news(event.incidentId).then((stories) {
        final raw = event.details['hidden'];
        final hidden = {if (raw is List) ...raw.map((id) => '$id')};
        return [
          for (final story in stories)
            if (!hidden.contains(story.id)) story,
        ];
      });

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

  String get _dates {
    DateTime? p(String? s) => s == null ? null : DateTime.tryParse(s);
    final a = p(event.actualStartDate);
    final b = p(event.actualEndDate);
    if (a != null && b != null && b.isAfter(a)) {
      if (a.year != b.year) {
        return '${DateFormat('MMM d, y').format(a)} – '
            '${DateFormat('MMM d, y').format(b)}';
      }
      return a.month == b.month
          ? '${DateFormat('MMM d').format(a)}–${b.day}, ${b.year}'
          : '${DateFormat('MMM d').format(a)} – '
                '${DateFormat('MMM d, y').format(b)}';
    }
    if (a != null) return DateFormat('MMM d, y').format(a);
    // An expected date is a day (2027-02-01), a month (2027-02) or words.
    final e = event.expectedDate ?? '';
    if (e.length == 10 && p(e) != null) {
      return DateFormat('MMM d, y').format(p(e)!);
    }
    final m = e.length == 7 ? p('$e-01') : null;
    return m == null ? e : DateFormat('MMM y').format(m);
  }

  String get _shownDates => event.details['tentative'] == true
      ? trf('Tentative {dates}', {'dates': _dates})
      : _dates;

  void _open(List<NewsArticle> news, int i) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StoryPagerPage(
        events: news,
        initialIndex: i,
        incidentId: event.incidentId,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PulseBriefingPages(
    event: event,
    layout: _layout,
    dates: _shownDates,
    news: _news,
    onRetry: _retryNews,
    onOpen: _open,
    onSeeAll: _story,
  );
}
