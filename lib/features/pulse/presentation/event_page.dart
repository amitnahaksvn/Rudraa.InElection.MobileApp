import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/pages/story_pager_page.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../data/pulse_event.dart';
import '../data/static_pulses.dart';
import 'pulse_embed.dart';
import 'pulse_insight.dart';
import 'pulse_parts.dart';
import 'pulse_photo.dart';
import 'pulse_story_reader.dart';
import 'summit_view.dart';

// The page of one major event, drawn as an insight a reader can settle into:
// its photograph, name and line on one card, then key highlights, the latest
// developments and what has happened so far — each section scannable, each
// word set at a size meant to be read. Like every Pulse detail page it fits
// one screen with no scrolling: sections are swipeable pages (dashboard,
// highlights, teams, developments, moments), each capped to the window.
// Only large accessibility text scrolls.
//
// What it shows comes from the event record and its `details` object. Nothing
// stands in for what is missing: a section the record has nothing for is left
// out.
//   venue         where it happens
//   heroImage     the picture over the hero (else the event's own image)
//   highlights    [{icon, value, label}]   icon: people, globe, leaf,
//                 handshake, flag, calendar, trophy, star, institution
//   agenda        [{date, text}]   the dates, timeline or fixtures
//   moments       [{date, text}]   what has happened
// Agenda and moments are listed together, as Key Moments.
//   participants  [{name, flag}]   flag is the country's flag emoji; sports
//                 teams have no flag
//   moreParticipants  how many more are not shown
//   hidden        ids of stories tagged to the event that are not about it
//
// The templates ([EventLayout]) differ in which of these they show, in what
// order and under what heading.

/// summit: a summit, drawn with the summit template ([SummitView] on the
/// dashboard, `StoryTemplate.summit` on story cards) — every Summit-type
/// Pulse uses it, so a future summit needs only its data. tour: a visit,
/// or a type with no template of its own. briefing: a government calendar
/// (a parliament session, the Budget, the census). conflict: a war.
/// festival: a pilgrimage or gathering. sports: a tournament.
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

const _icons = <String, IconData>{
  'growth': Icons.bar_chart_rounded,
  'coins': Icons.savings_rounded,
  'infra': Icons.engineering_rounded,
  'target': Icons.track_changes_rounded,
  'doc': Icons.description_rounded,
  'people': Icons.groups_rounded,
  'globe': Icons.public_rounded,
  'leaf': Icons.eco_rounded,
  'handshake': Icons.handshake_rounded,
  'institution': Icons.account_balance_rounded,
  'flag': Icons.flag_rounded,
  'calendar': Icons.calendar_month_rounded,
  'trophy': Icons.emoji_events_rounded,
  'star': Icons.star_rounded,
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

  Map<String, dynamic> get _d => event.details;

  /// The event's stories, without those its record says do not belong here.
  late Future<List<NewsArticle>> _news = _loadNews();

  void _retryNews() => setState(() {
    _news = _loadNews();
  });

  Future<List<NewsArticle>> _loadNews() =>
      StaticPulses.isStatic(event.incidentId)
      // A static Pulse has no server record and no story feed to ask for.
      ? Future.value(const <NewsArticle>[])
      : PulseEvent.news(event.incidentId).then((stories) {
          final raw = _d['hidden'];
          final hidden = {if (raw is List) ...raw.map((id) => '$id')};
          return [
            for (final story in stories)
              if (!hidden.contains(story.id)) story,
          ];
        });

  /// A list from the record, empty where it has none.
  List<Map<String, dynamic>> _list(String key) {
    final raw = _d[key];
    return [
      if (raw is List)
        for (final e in raw)
          if (e is Map) Map<String, dynamic>.from(e),
    ];
  }

  String? _text(String key) {
    final v = _d[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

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

  String get _shownDates => _d['tentative'] == true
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
  Widget build(BuildContext context) {
    pulseTone(context);
    if (_layout == EventLayout.summit) return _summit();
    return Scaffold(
      backgroundColor: civicColors(context).bg,
      body: FutureBuilder<List<NewsArticle>>(
        future: _news,
        builder: (context, snap) =>
            PulseDetailPager(pages: _pages(context, snap)),
      ),
    );
  }

  /// One screen per page, in reading order; a section with nothing to
  /// show is left out. Long lists are chunked across pages, not scrolled.
  List<Widget> _pages(
    BuildContext context,
    AsyncSnapshot<List<NewsArticle>> snap,
  ) {
    final compact = MediaQuery.sizeOf(context).height < 730;
    final news = snap.data ?? const <NewsArticle>[];
    final (:title, list: moments) = pulseMoments(event, news, limit: null);
    return [
      _page([_topBar(), const SizedBox(height: 10), Expanded(child: _hero())]),
      if (_list('highlights').isNotEmpty)
        _page([Expanded(child: _highlights())]),
      if (_layout == EventLayout.sports && _list('participants').isNotEmpty)
        for (final (i, chunk) in pulseChunks(
          _list('participants'),
          compact ? 24 : 32,
        ).indexed)
          _page([
            Expanded(
              child: _participants(
                chunk,
                last:
                    i ==
                    pulseChunks(
                          _list('participants'),
                          compact ? 24 : 32,
                        ).length -
                        1,
              ),
            ),
          ]),
      if (snap.connectionState != ConnectionState.done ||
          snap.hasError ||
          (news.isEmpty && event.developments > 0))
        _page([Expanded(child: _updatesState(snap))])
      else if (news.isNotEmpty)
        for (final (i, chunk) in pulseChunks(
          news.take(compact ? 8 : 10).toList(),
          compact ? 4 : 5,
        ).indexed)
          _page([
            Expanded(
              child: _updatesPage(
                news,
                chunk,
                offset: i * (compact ? 4 : 5),
                first: i == 0,
              ),
            ),
          ]),
      for (final chunk in pulseChunks(moments, compact ? 4 : 5))
        _page([Expanded(child: _momentsPage(title, chunk))]),
    ];
  }

  /// A page's frame: the gutter, the device edges, room for the capsule,
  /// and a readable measure on a tablet.
  Widget _page(List<Widget> children) {
    final pad = MediaQuery.viewPaddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PulseInsight.gutter,
        pad.top + 8,
        PulseInsight.gutter,
        pad.bottom + 62,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _summit() => SummitView(
    event: event,
    dates: _shownDates,
    news: _news,
    onRetry: _retryNews,
    onSeeAll: _story,
    onOpen: _open,
  );

  /// The way back and the name of the place, kept quiet above the card.
  Widget _topBar() => Row(
    children: [
      if (!PulseEmbed.of(context)) const AppBackButton(),
      Expanded(
        child: Center(
          child: Text.rich(
            TextSpan(
              text: 'CIVIX ',
              children: [
                TextSpan(
                  text: 'PULSE',
                  style: TextStyle(color: PulseInsight.accent(context)),
                ),
              ],
            ),
            style: pulseSans(
              14.5,
              color: PulseInsight.ink(context),
              weight: FontWeight.w700,
            ).copyWith(letterSpacing: 0.6),
          ),
        ),
      ),
      // Balances the back button, so the name sits in the middle.
      SizedBox(width: PulseEmbed.of(context) ? 0 : 40),
    ],
  );

  /// The topic itself, as one insight card: photograph, status, name, the
  /// line that sums it up, when and where, and what to do next.
  Widget _hero() {
    final image = _text('heroImage') ?? event.imageUrl ?? event.picture;
    final venue = _text('venue');
    final tagline = event.tagline?.trim();
    final credit = event.imageCredit?.trim();
    final meta = <(IconData, String)>[
      if (_shownDates.isNotEmpty) (Icons.calendar_month_rounded, _shownDates),
      if (venue != null) (Icons.location_on_rounded, venue),
      if (event.seats != null)
        (Icons.event_seat_rounded, trf('{n} Seats', {'n': '${event.seats}'})),
      if (event.developments > 0)
        (Icons.newspaper_rounded, '${event.developments} updates'),
    ];
    return PulseInsightCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The photograph takes the room the words leave, so the
          // dashboard is one screen on a short phone and a tall one.
          if (event.details['static'] == true)
            Expanded(
              child: Align(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: SizedBox.expand(
                    child: ColoredBox(
                      color: PulseInsight.accent(context)
                          .withValues(alpha: 0.14),
                      child: Icon(
                        event.details['staticIcon'] == 'parliament'
                            ? Icons.account_balance_rounded
                            : Icons.train_rounded,
                        size: 52,
                        color: PulseInsight.accent(context),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else if (image.isNotEmpty)
            Expanded(
              child: Align(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PulsePhoto(
                        imageUrl: image,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorWidget: (_, _, _) => ColoredBox(
                          color: civicColors(context).surface2,
                          child: Icon(
                            Icons.newspaper_rounded,
                            size: 44,
                            color: PulseInsight.soft(context),
                          ),
                        ),
                      ),
                      if (event.status.isNotEmpty)
                        Positioned(
                          left: 14,
                          top: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCC04151C),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: event.status == 'Ongoing'
                                        ? const Color(0xFFFF5A5A)
                                        : const Color(0xFFF5B942),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  tr(event.status).toUpperCase(),
                                  style: pulseSans(
                                    11.5,
                                    color: Colors.white,
                                    weight: FontWeight.w800,
                                  ).copyWith(letterSpacing: 0.8),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            )
          else
            const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PulseInsight.cardPadding,
              18,
              PulseInsight.cardPadding,
              PulseInsight.cardPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (credit != null && credit.isNotEmpty) ...[
                  Text(
                    credit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PulseInsight.meta(context),
                  ),
                  const SizedBox(height: 10),
                ],
                Semantics(
                  header: true,
                  child: Text(
                    event.name.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: PulseInsight.headline(context, size: 28),
                  ),
                ),
                if (tagline != null && tagline.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    tagline,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: PulseInsight.standfirst(context),
                  ),
                ],
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (icon, text) in meta)
                        PulseInsightChip(text: text, icon: icon),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                _actions(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Read the story, follow it, share it — in that order, at a size a thumb
  /// can find.
  Widget _actions() {
    final accent = PulseInsight.accent(context);
    return Row(
      children: [
        if (event.hasStory) ...[
          Expanded(
            child: FilledButton.icon(
              onPressed: () => openPulseStory(context, event),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: PulseInsight.isDark(context)
                    ? const Color(0xFF002331)
                    : Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: pulseSans(14.5, weight: FontWeight.w700),
              ),
              icon: const Icon(Icons.auto_stories_rounded, size: 18),
              label: Text(tr('Read the story')),
            ),
          ),
          const SizedBox(width: 10),
        ],
        ValueListenableBuilder(
          valueListenable: StoryFollows.follows,
          builder: (context, _, _) {
            final on = StoryFollows.isFollowing(event.incidentId);
            return _iconAction(
              on
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              on ? tr('Unfollow this story') : tr('Follow this story'),
              () => toggleFollow(context, pulseArticle(event)),
              key: FollowStoryButton.buttonKey,
              active: on,
            );
          },
        ),
        const SizedBox(width: 10),
        Builder(
          builder: (context) => _iconAction(
            Icons.ios_share_rounded,
            tr('Share'),
            () => sharePulse(context, [
              event.name,
              _shownDates,
              _text('venue'),
            ], incidentId: event.incidentId),
          ),
        ),
      ],
    );
  }

  Widget _iconAction(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Key? key,
    bool active = false,
  }) {
    final accent = PulseInsight.accent(context);
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: active
              ? accent.withValues(alpha: 0.16)
              : civicColors(context).surface2.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: active ? accent : PulseInsight.edge(context),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: key,
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(
                icon,
                size: 20,
                color: active ? accent : PulseInsight.ink(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The figures that matter, as tiles a reader can scan two at a time,
  /// filling their page.
  Widget _highlights() {
    final items = _list('highlights').take(4).toList();
    Widget tile(Map<String, dynamic> h) => PulseInsightCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: PulseInsight.accent(context)
                  .withValues(alpha: PulseInsight.isDark(context) ? 0.16 : 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _icons[h['icon']] ?? Icons.star_rounded,
              color: PulseInsight.accent(context),
              size: 20,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${h['value'] ?? ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PulseInsight.headline(context, size: 20),
          ),
          if (h['label'] != null) ...[
            const SizedBox(height: 4),
            Flexible(
              child: Text(
                '${h['label']}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: PulseInsight.body(
                  context,
                  size: 13.5,
                  color: PulseInsight.soft(context),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PulseInsightHeading(text: tr('Key Highlights')),
        for (final row in pulseChunks(items, 2))
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (final h in row) Expanded(child: tile(h)),
                  if (row.length == 1) const Spacer(),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// One page of countries or teams.
  Widget _participants(List<Map<String, dynamic>> chunk, {required bool last}) {
    final more = (_d['moreParticipants'] as num?)?.toInt() ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PulseInsightHeading(text: tr('Teams')),
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in chunk)
                  PulseInsightChip(
                    text: [
                      if ('${p['flag'] ?? ''}'.isNotEmpty) '${p['flag']}',
                      '${p['name']}',
                    ].join(' '),
                  ),
                if (more > 0 && last)
                  PulseInsightChip(text: trf('+{n} more', {'n': '$more'})),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Developments while they load, fail, or there are none: one page.
  Widget _updatesState(AsyncSnapshot<List<NewsArticle>> snap) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PulseInsightHeading(text: tr('Latest Developments')),
      Expanded(
        child: Center(
          child: snap.connectionState != ConnectionState.done
              ? CircularProgressIndicator(color: PulseInsight.accent(context))
              : snap.hasError
              ? TextButton(
                  onPressed: _retryNews,
                  child: Text(
                    tr('Could not load the stories. Try again'),
                    style: PulseInsight.body(
                      context,
                      size: 14,
                      color: PulseInsight.soft(context),
                    ),
                  ),
                )
              : Text(
                  tr('No updates yet.'),
                  style: PulseInsight.body(
                    context,
                    size: 14,
                    color: PulseInsight.soft(context),
                  ),
                ),
        ),
      ),
    ],
  );

  /// One page of developments: capped rows, the rest behind See All.
  Widget _updatesPage(
    List<NewsArticle> all,
    List<NewsArticle> chunk, {
    required int offset,
    required bool first,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PulseInsightHeading(
        text: tr('Latest Developments'),
        trailing: first
            ? InkWell(
                onTap: _story,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tr('See All'),
                        style: pulseSans(
                          13,
                          color: PulseInsight.accent(context),
                          weight: FontWeight.w700,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: PulseInsight.accent(context),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              )
            : null,
      ),
      for (final (i, article) in chunk.indexed)
        Expanded(child: _updateRow(all, offset + i, article)),
    ],
  );

  Widget _updateRow(List<NewsArticle> all, int index, NewsArticle article) {
    final image = article.imageUrl ?? article.thumbnailUrl;
    final when = article.displayTime;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PulseInsightCard(
        padding: EdgeInsets.zero,
        onTap: () => _open(all, index),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 96,
              child: image == null
                  ? ColoredBox(
                      color: civicColors(context).surface2,
                      child: Icon(
                        Icons.newspaper_rounded,
                        color: PulseInsight.soft(context),
                        size: 24,
                      ),
                    )
                  : PulsePhoto(
                      imageUrl: image,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => ColoredBox(
                        color: civicColors(context).surface2,
                        child: Icon(
                          Icons.newspaper_rounded,
                          color: PulseInsight.soft(context),
                          size: 24,
                        ),
                      ),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        article.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: PulseInsight.body(
                          context,
                          size: 14.5,
                          weight: FontWeight.w700,
                        ).copyWith(height: 1.35),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      [
                        if (article.source.isNotEmpty) article.source,
                        if (when != null)
                          DateFormat('d MMM').format(when.toLocal()),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PulseInsight.meta(context),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One page of every moment on record, or else what the stories tell.
  Widget _momentsPage(String title, List<PulseMoment> chunk) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PulseInsightHeading(text: title),
      Expanded(
        child: PulseInsightCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, m) in chunk.indexed)
                Expanded(child: _moment(m, last: i == chunk.length - 1)),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _moment(PulseMoment m, {required bool last}) {
    final accent = PulseInsight.accent(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 22,
          child: Column(
            children: [
              const SizedBox(height: 5),
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                  border: Border.all(color: accent, width: 2),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    color: accent.withValues(alpha: 0.35),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (m.date.isNotEmpty)
                  Text(
                    m.date.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PulseInsight.label(context),
                  ),
                if (m.text.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Flexible(
                    child: Text(
                      m.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: PulseInsight.body(context, size: 15),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
