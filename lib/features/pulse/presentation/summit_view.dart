import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../data/pulse_event.dart';
import 'pulse_embed.dart';
import 'pulse_insight.dart';
import 'pulse_parts.dart';
import 'pulse_photo.dart';
import 'pulse_story_reader.dart';
import 'pulse_story_templates.dart';

// The summit template's dashboard: the page every Summit-type Pulse
// (G20, BRICS and every future summit) opens with, drawn at the calmer
// G20 scale — cream ground, a rounded photograph card, a 28sp headline,
// status/date/developments chips, highlight figures, the focus areas,
// who is in the room, the latest developments and the key moments.
//
// It is responsive, not a scaled canvas: type is set at reading sizes
// and honours the reader's text size. Like every Pulse detail page it
// fits one screen with no scrolling: the sections are swipeable pages
// (dashboard, why, agenda, results, developments, who was there,
// moments), each capped to the window. Only large accessibility text
// scrolls. Every section comes from the event's record; a part
// with nothing to show is left out, so a new summit needs only data:
//   category/venue   the kicker and where it happens
//   heroImage        the photograph (else the event's own)
//   highlights       [{icon, value, label, sub}]  the figures that matter
//   about / why      the words under the headline / why it matters
//   whyImage         the picture beside "why"
//   focus            [{icon, label, detail}]  icon: growth, handshake,
//                    leaf, chip, bolt, people, globe, institution,
//                    coins, infra, target, flag, star
//   participants     [{name, flag}]  the members, flag an emoji
//   guests           [{name, flag}]  invited guests
//   outcomes         [text]          what the summit decided
//   didYouKnow       one fact, in the navy strip
//   moments          [{date, text}]  what has happened, newest first
//
// Story cards the server names `"summit"` are drawn by the same design
// in pulse_story_templates.dart; this is its dashboard half.

class SummitView extends StatefulWidget {
  final PulseEvent event;
  final String dates;
  final Future<List<NewsArticle>> news;
  final VoidCallback? onRetry;
  final void Function(List<NewsArticle> news, int index) onOpen;
  final VoidCallback onSeeAll;

  const SummitView({
    super.key,
    required this.event,
    required this.dates,
    required this.news,
    this.onRetry,
    required this.onOpen,
    required this.onSeeAll,
  });

  @override
  State<SummitView> createState() => _SummitViewState();
}

class _SummitViewState extends State<SummitView> {
  PulseEvent get event => widget.event;
  Map<String, dynamic> get _d => event.details;

  String? _text(String key) {
    final value = _d[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  List<Map<String, dynamic>> _list(String key) => [
    if (_d[key] case final List<dynamic> raw)
      for (final e in raw)
        if (e is Map) Map<String, dynamic>.from(e),
  ];

  List<({String name, String? flag, bool guest})> _room(
    String key,
    bool guest,
  ) => [
    for (final c in _list(key))
      if ('${c['name'] ?? ''}'.trim().isNotEmpty)
        (
          name: '${c['name']}'.trim(),
          flag: '${c['flag'] ?? ''}'.trim().isEmpty
              ? null
              : '${c['flag']}'.trim(),
          guest: guest,
        ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PulseInsight.cream,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: FutureBuilder<List<NewsArticle>>(
          future: widget.news,
          builder: (context, snap) =>
              PulseDetailPager(pages: _pages(context, snap)),
        ),
      ),
    );
  }

  /// One screen per page, in reading order; a section with nothing to
  /// show is left out. Long lists (developments, the room, moments) are
  /// chunked across pages rather than scrolled.
  List<Widget> _pages(
    BuildContext context,
    AsyncSnapshot<List<NewsArticle>> snap,
  ) {
    final compact = MediaQuery.sizeOf(context).height < 730;
    final all = snap.data ?? const <NewsArticle>[];
    final ordered = [
      ...all.where(PulseEvent.isKey),
      ...all.where((a) => !PulseEvent.isKey(a)),
    ];
    final (:title, list: moments) = pulseMoments(event, all, limit: null);
    final room = [..._room('participants', false), ..._room('guests', true)];
    return [
      _page([_topBar(), const SizedBox(height: 10), Expanded(child: _hero())]),
      if (_text('why') != null) _page([Expanded(child: _why())]),
      if (_list('focus').isNotEmpty) _page([Expanded(child: _focus())]),
      if (_outcomes.isNotEmpty) _page([Expanded(child: _outcomesSection())]),
      // Developments: the first pages of stories, the rest behind See All.
      if (snap.connectionState != ConnectionState.done ||
          snap.hasError ||
          (ordered.isEmpty && event.developments > 0))
        _page([Expanded(child: _latestState(snap))])
      else if (ordered.isNotEmpty)
        for (final (i, chunk) in pulseChunks(
          ordered.take(compact ? 8 : 10).toList(),
          compact ? 4 : 5,
        ).indexed)
          _page([
            Expanded(
              child: _latestPage(
                ordered,
                chunk,
                offset: i * (compact ? 4 : 5),
                first: i == 0,
              ),
            ),
          ]),
      for (final chunk in pulseChunks(room, compact ? 24 : 32))
        _page([Expanded(child: _attending(chunk))]),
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

  /// The way back, the name, and the template's own pill — the same
  /// header the reader floats over a summit story page.
  Widget _topBar() => Row(
    children: [
      if (!PulseEmbed.of(context)) const AppBackButton(),
      Expanded(
        child: Center(
          child: Text.rich(
            const TextSpan(
              text: 'CIVIX ',
              children: [
                TextSpan(
                  text: 'PULSE',
                  style: TextStyle(color: PulseInsight.teal),
                ),
              ],
            ),
            style: pulseSans(
              14.5,
              color: PulseInsight.inkOnCream,
              weight: FontWeight.w800,
            ).copyWith(letterSpacing: 0.6),
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: PulseInsight.navy,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'SUMMIT',
          style: pulseSans(
            10,
            color: PulseInsight.cream,
            weight: FontWeight.w800,
          ).copyWith(letterSpacing: 0.8),
        ),
      ),
    ],
  );

  /// The summit itself: photograph, name, chips, the line that sums it
  /// up, the highlight figures and what to do next.
  Widget _hero() {
    final image = _text('heroImage') ?? event.imageUrl ?? event.picture;
    final venue = _text('venue');
    final kicker = [
      _text('category') ?? tr('Summit'),
      if (venue != null) venue,
    ].join(' · ').toUpperCase();
    final meta = <String>[
      if (event.status.trim().isNotEmpty) event.status.trim(),
      if (widget.dates.isNotEmpty) widget.dates,
      if (event.developments > 0) '${event.developments} ${tr('developments')}',
    ];
    final highlights = _list('highlights').take(3).toList();
    final didYouKnow = _text('didYouKnow');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The photograph takes the room the words leave, so the whole
        // dashboard is one screen on a short phone and a tall one alike.
        Expanded(
          child: Align(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 210),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox.expand(
                  child: PulsePhoto(
                    imageUrl: image,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorWidget: (_, _, _) => const _SummitPanel(),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: PulseInsight.teal,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                kicker,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: pulseSans(
                  11,
                  color: PulseInsight.teal,
                  weight: FontWeight.w800,
                ).copyWith(letterSpacing: 1.1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            event.name.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PulseInsight.headline(
              context,
              size: 28,
              color: PulseInsight.inkOnCream,
            ),
          ),
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final (i, text) in meta.indexed) _chip(text, filled: i == 0),
            ],
          ),
        ],
        if (event.tagline?.trim().isNotEmpty ?? false) ...[
          const SizedBox(height: 12),
          Text(
            event.tagline!.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: pulseSans(
              15,
              color: PulseInsight.inkOnCream,
              weight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ],
        if (_text('about') != null) ...[
          const SizedBox(height: 8),
          Text(
            _text('about')!,
            maxLines: MediaQuery.sizeOf(context).height < 730 ? 2 : 3,
            overflow: TextOverflow.ellipsis,
            style: pulseSans(15, color: PulseInsight.softOnCream, height: 1.5),
          ),
        ],
        if (highlights.isNotEmpty) ...[
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                for (final h in highlights)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: PulseInsight.creamSoft),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${h['value'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PulseInsight.headline(
                              context,
                              size: 20,
                              color: PulseInsight.teal,
                            ),
                          ),
                          if ('${h['label'] ?? ''}'.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              [
                                '${h['label']}',
                                if ('${h['sub'] ?? ''}'.isNotEmpty)
                                  '${h['sub']}',
                              ].join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: pulseSans(
                                11.5,
                                color: PulseInsight.softOnCream,
                                weight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (didYouKnow != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: PulseInsight.navy,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              didYouKnow,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: PulseInsight.headline(
                context,
                size: 14.5,
                color: PulseInsight.cream,
              ).copyWith(height: 1.35, fontStyle: FontStyle.italic),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _actions(),
      ],
    );
  }

  Widget _chip(String text, {bool filled = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: filled
          ? PulseInsight.navy
          : PulseInsight.teal.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: pulseSans(
        11.5,
        color: filled ? PulseInsight.cream : PulseInsight.tealDeep,
        weight: FontWeight.w700,
        height: 1.25,
      ),
    ),
  );

  /// Read the story, follow it, share it — as on the other dashboards.
  Widget _actions() => Row(
    children: [
      if (event.hasStory) ...[
        Expanded(
          child: FilledButton.icon(
            onPressed: () => openPulseStory(context, event),
            style: FilledButton.styleFrom(
              backgroundColor: PulseInsight.teal,
              foregroundColor: Colors.white,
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
            widget.dates,
            _text('venue'),
          ], incidentId: event.incidentId),
        ),
      ),
    ],
  );

  Widget _iconAction(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Key? key,
    bool active = false,
  }) => Semantics(
    button: true,
    label: label,
    child: Tooltip(
      message: label,
      child: Material(
        color: active
            ? PulseInsight.teal.withValues(alpha: 0.16)
            : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: active ? PulseInsight.teal : PulseInsight.creamSoft,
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
              color: active ? PulseInsight.teal : PulseInsight.inkOnCream,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _heading(String text, {VoidCallback? onSeeAll}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: PulseInsight.teal,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PulseInsight.headline(
                context,
                size: 19,
                color: PulseInsight.inkOnCream,
              ),
            ),
          ),
        ),
        if (onSeeAll != null)
          InkWell(
            onTap: onSeeAll,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(
                children: [
                  Text(
                    tr('See All'),
                    style: pulseSans(
                      13,
                      color: PulseInsight.teal,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: PulseInsight.teal,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _why() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(tr('Why it matters')),
      if (_text('whyImage') != null) ...[
        Expanded(
          child: Align(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox.expand(
                  child: PulsePhoto(
                    imageUrl: _text('whyImage')!,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => const _SummitPanel(),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ] else
        const Spacer(),
      Text(
        _text('why')!,
        maxLines: 8,
        overflow: TextOverflow.ellipsis,
        style: pulseSans(15, color: PulseInsight.inkOnCream, height: 1.55),
      ),
      const Spacer(),
    ],
  );

  /// The agenda: one white card per focus area, its icon in a teal disc.
  Widget _focus() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(tr('Key Focus Areas')),
      for (final f in _list('focus').take(6))
        Flexible(
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PulseInsight.creamSoft),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: PulseInsight.teal.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    storyIcon('${f['icon'] ?? ''}'),
                    size: 18,
                    color: PulseInsight.tealDeep,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${f['label'] ?? ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: pulseSans(
                          14.5,
                          color: PulseInsight.inkOnCream,
                          weight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if ('${f['detail'] ?? ''}'.trim().isNotEmpty)
                        Text(
                          '${f['detail']}'.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: pulseSans(
                            12.5,
                            color: PulseInsight.softOnCream,
                            height: 1.4,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  List<String> get _outcomes => [
    if (_d['outcomes'] case final List<dynamic> raw)
      for (final o in raw)
        if (o is String && o.trim().isNotEmpty) o.trim(),
  ];

  Widget _outcomesSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(tr('Summit Results')),
      Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PulseInsight.creamSoft),
          ),
          child: Column(
            children: [
              for (final outcome in _outcomes.take(6))
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.check_circle_rounded,
                            color: PulseInsight.teal,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            outcome,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: pulseSans(
                              15,
                              color: PulseInsight.inkOnCream,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  /// Developments while they load, fail, or there are none: one page.
  Widget _latestState(AsyncSnapshot<List<NewsArticle>> snap) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(tr('Latest Developments')),
      Expanded(
        child: Center(
          child: snap.connectionState != ConnectionState.done
              ? const CircularProgressIndicator(color: PulseInsight.teal)
              : snap.hasError && widget.onRetry != null
              ? TextButton(
                  onPressed: widget.onRetry,
                  child: Text(
                    tr('Could not load the stories. Try again'),
                    style: pulseSans(14, color: PulseInsight.softOnCream),
                  ),
                )
              : Text(
                  tr('No updates yet.'),
                  style: pulseSans(14, color: PulseInsight.softOnCream),
                ),
        ),
      ),
    ],
  );

  /// One page of developments, key stories first: capped rows, the rest
  /// behind See All. No list to scroll inside the page.
  Widget _latestPage(
    List<NewsArticle> all,
    List<NewsArticle> chunk, {
    required int offset,
    required bool first,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(
        tr('Latest Developments'),
        onSeeAll: first ? widget.onSeeAll : null,
      ),
      for (final (i, article) in chunk.indexed)
        Expanded(child: _storyRow(all, offset + i, article)),
    ],
  );

  Widget _storyRow(List<NewsArticle> all, int index, NewsArticle article) {
    final image = article.imageUrl ?? article.thumbnailUrl;
    final when = article.displayTime;
    final blank = ColoredBox(
      color: PulseInsight.creamSoft,
      child: const Center(
        child: Icon(
          Icons.newspaper_rounded,
          color: PulseInsight.softOnCream,
          size: 24,
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: PulseInsight.creamSoft),
        ),
        child: InkWell(
          onTap: () => widget.onOpen(all, index),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 96,
                child: image == null
                    ? blank
                    : PulsePhoto(
                        imageUrl: image,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => blank,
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
                          style: pulseSans(
                            14.5,
                            color: PulseInsight.inkOnCream,
                            weight: FontWeight.w700,
                            height: 1.35,
                          ),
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
                        style: pulseSans(
                          11.5,
                          color: PulseInsight.softOnCream,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Center(
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: PulseInsight.teal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Who is in the room, one page of flag chips at a time; guests are
  /// labelled on their chip.
  Widget _attending(List<({String name, String? flag, bool guest})> chunk) {
    final total =
        _room('participants', false).length + _room('guests', true).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading('${tr('Participating Countries')}  •  $total'),
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final country in chunk)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: PulseInsight.creamSoft),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (country.flag != null) ...[
                          Text(
                            country.flag!,
                            style: const TextStyle(fontSize: 13),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          country.name,
                          style: pulseSans(
                            12,
                            color: PulseInsight.inkOnCream,
                            weight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        if (country.guest) ...[
                          const SizedBox(width: 6),
                          Text(
                            tr('Guest'),
                            style: pulseSans(
                              11,
                              color: PulseInsight.teal,
                              weight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One page of what has happened, on the timeline rail.
  Widget _momentsPage(String title, List<PulseMoment> chunk) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(title),
      Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PulseInsight.creamSoft),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, moment) in chunk.indexed)
                Expanded(
                  child: Row(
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
                                color: PulseInsight.teal,
                                border: Border.all(
                                  color: PulseInsight.teal,
                                  width: 2,
                                ),
                              ),
                            ),
                            if (i != chunk.length - 1)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: PulseInsight.teal.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            bottom: i == chunk.length - 1 ? 8 : 16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (moment.date.isNotEmpty)
                                Text(
                                  moment.date.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: pulseSans(
                                    11,
                                    color: PulseInsight.teal,
                                    weight: FontWeight.w800,
                                  ).copyWith(letterSpacing: 0.8),
                                ),
                              if (moment.text.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Flexible(
                                  child: Text(
                                    moment.text,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: pulseSans(
                                      15,
                                      color: PulseInsight.inkOnCream,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// The hero a summit with no photograph gets: a dawn gradient, a saffron
/// disc and a globe, so it reads as designed rather than missing.
class _SummitPanel extends StatelessWidget {
  const _SummitPanel();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [PulseInsight.navyDeep, PulseInsight.tealDeep],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          right: -46,
          top: -30,
          child: Container(
            width: 150,
            height: 150,
            decoration: const BoxDecoration(
              color: PulseInsight.amber,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const Center(
          child: Icon(
            Icons.public_rounded,
            size: 52,
            color: PulseInsight.cream,
          ),
        ),
      ],
    ),
  );
}
