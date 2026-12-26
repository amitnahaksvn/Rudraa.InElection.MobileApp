import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../../../core/localization/app_localizations.dart';
import '../data/pulse_event.dart';
import 'templates/elections_template.dart';
import 'templates/pulse_template.dart';
import 'templates/summits_template.dart';

// The page of one major event: five swipeable briefing pages, one screen
// each — cover, the topic's own three pages, and The Story So Far — drawn
// by the template of its type.
//
// What it shows comes from the event record and its `details` object, and
// from its news, which is folded into the pages and never replaces them.
// Nothing stands in for what is missing: a fixture or date not yet announced
// is marked "Awaited", and a card with no story says there is none.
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
//   didYouKnow    a fact for the festival page
//   hidden        ids of stories tagged to the event that are not about it
//
// Which template draws it is [PulseTopic]'s to say.

/// The seven types of Pulse topic, as the Pulse page's pills name them. Each
/// has one template of the same name in `templates/`, and every topic of the
/// type is drawn by it.
enum PulseTopic {
  summits,
  elections,
  sports,
  government,
  diplomacy,
  festivals,
  conflicts;

  /// The record's `Details.tab` decides, so a topic opens the template of the
  /// pill it is listed under. A record without one goes by its type.
  static PulseTopic of(PulseEvent event) {
    final tab = event.tab.toLowerCase();
    for (final topic in values) {
      if (topic.name == tab) return topic;
    }
    return switch (event.type) {
      'Summit' => summits,
      'Sports' => sports,
      'ParliamentSession' || 'UnionBudget' || 'Briefing' => government,
      'Festival' => festivals,
      'Conflict' => conflicts,
      final type? when type.endsWith('Election') => elections,
      _ => diplomacy,
    };
  }
}

class EventPage extends StatefulWidget {
  final PulseEvent event;

  const EventPage({super.key, required this.event});

  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  late PulseEvent event = widget.event;

  /// The event's stories, without those its record says do not belong here.
  late Future<List<NewsArticle>> _news = _loadNews();

  void _retryNews() => setState(() {
    _news = _loadNews();
  });

  Future<List<NewsArticle>> _loadNews() =>
      // A summit shows every critical story, so it needs them all.
      (PulseTopic.of(event) == PulseTopic.summits
              ? PulseEvent.allNews
              : PulseEvent.news)(event.incidentId)
          .then((stories) {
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
  Widget build(BuildContext context) => switch (PulseTopic.of(event)) {
    PulseTopic.elections => ElectionsTemplate(event: event),
    PulseTopic.summits => SummitsTemplate(
      event: event,
      dates: _shownDates,
      news: _news,
      onRetry: _retryNews,
      onOpen: _open,
      onSeeAll: _story,
    ),
    PulseTopic.sports => SportsTemplate(
      event: event,
      dates: _shownDates,
      news: _news,
      onRetry: _retryNews,
      onOpen: _open,
      onSeeAll: _story,
    ),
    PulseTopic.government => GovernmentTemplate(
      event: event,
      dates: _shownDates,
      news: _news,
      onRetry: _retryNews,
      onOpen: _open,
      onSeeAll: _story,
    ),
    PulseTopic.diplomacy => DiplomacyTemplate(
      event: event,
      dates: _shownDates,
      news: _news,
      onRetry: _retryNews,
      onOpen: _open,
      onSeeAll: _story,
    ),
    PulseTopic.festivals => FestivalsTemplate(
      event: event,
      dates: _shownDates,
      news: _news,
      onRetry: _retryNews,
      onOpen: _open,
      onSeeAll: _story,
    ),
    PulseTopic.conflicts => ConflictsTemplate(
      event: event,
      dates: _shownDates,
      news: _news,
      onRetry: _retryNews,
      onOpen: _open,
      onSeeAll: _story,
    ),
  };
}
