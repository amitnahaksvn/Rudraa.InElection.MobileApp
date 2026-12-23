import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../news/data/story_follows.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/follow_story_button.dart';
import '../data/pulse_event.dart';
import 'pulse_editorial_theme.dart';
import 'pulse_embed.dart';
import 'pulse_event_pages.dart';
import 'pulse_parts.dart';
import 'pulse_photo.dart';

const _icons = <String, IconData>{
  'growth': Icons.bar_chart_rounded,
  'handshake': Icons.handshake_rounded,
  'leaf': Icons.eco_rounded,
  'chip': Icons.memory_rounded,
  'bolt': Icons.bolt_rounded,
  'people': Icons.groups_rounded,
  'globe': Icons.public_rounded,
  'institution': Icons.account_balance_rounded,
  'coins': Icons.savings_rounded,
  'infra': Icons.engineering_rounded,
  'target': Icons.track_changes_rounded,
  'flag': Icons.flag_rounded,
  'star': Icons.star_rounded,
  'doc': Icons.description_rounded,
  'calendar': Icons.calendar_month_rounded,
};

/// Diplomatic Dossier layout for Summit events (and any event whose record
/// defines `details.pages`).
///
/// Redesigned at true mobile scale (no 850px FittedBox shrink) with:
/// - "Why This Summit Matters" editorial lead (`Details.why`)
/// - Promoted "What Was Decided" verdict card for concluded summits (`outcomes`)
/// - Scannable 2-column Focus Pillars (no cramped 5-column squares)
/// - Interactive Members / Guests country explorer with clean expand cap
/// - Lightweight zero-scroll In-Feed Snapshot when inside `FeedPulsePage`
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
  String _countryFilter = 'all'; // all | members | guests
  bool _showAllCountries = false;
  bool _showAllOutcomes = false;
  bool _showAllMoments = false;

  PulseEvent get event => widget.event;

  String? _text(String key) {
    final v = event.details[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : null;
  }

  List<Map<dynamic, dynamic>> _list(String key) => [
    if (event.details[key] case final List<dynamic> raw)
      for (final item in raw)
        if (item is Map) item,
  ];

  List<String> get _outcomes => [
    if (event.details['outcomes'] case final List<dynamic> raw)
      for (final o in raw)
        if (o is String && o.trim().isNotEmpty) o.trim(),
  ];

  List<(Map<dynamic, dynamic>, bool)> get _membersAndGuests => [
    for (final c in _list('participants'))
      if (c['name'] != null) (c, false),
    for (final c in _list('guests'))
      if (c['name'] != null) (c, true),
  ];

  @override
  Widget build(BuildContext context) {
    pulseTone(context);
    final c = civicColors(context);
    final theme = PulseTheme.of(context, event);

    // Inside the vertical For You feed: show a clean, non-bulky 1-screen hook
    // card instead of trapping the reader in a long scrollable dossier.
    if (PulseEmbed.of(context)) {
      return _inFeedCard(context, theme);
    }

    final pad = MediaQuery.viewPaddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.bg,
        body: FutureBuilder<List<NewsArticle>>(
          future: widget.news,
          builder: (context, snap) {
            final customPages = _customPages(context, snap, theme);
            if (customPages.isNotEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(context, theme, pad.top),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: pad.bottom + 8),
                      child: PulsePages(
                        customPages,
                        on: theme.accent,
                        off: c.inkFaint,
                      ),
                    ),
                  ),
                ],
              );
            }
            return ListView(
              padding: EdgeInsets.only(bottom: pad.bottom + 28),
              children: [
                _hero(context, theme, pad.top),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _dossierSections(context, snap, theme),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Compact, editorial hero with prestige teal-gold tone.
  Widget _hero(BuildContext context, PulseTheme theme, double topInset) {
    final image = _text('heroImage') ?? event.imageUrl ?? event.picture;
    final venue = _text('venue');
    final name = event.name.trim();
    final year = RegExp(r'\s(\d{4})$').firstMatch(name);
    final head = year == null ? name : name.substring(0, year.start);
    final isEnded = event.status == 'Ended';
    final isLive =
        event.status == 'Ongoing' ||
        event.status == 'Extended' ||
        event.status == 'Suspended';
    final statusLabel = isEnded
        ? tr('Concluded')
        : isLive
        ? tr('Live Summit')
        : tr('Upcoming Summit');

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: theme.heroGradient,
          ),
        ),
        child: Stack(
          children: [
            if (image.startsWith('http'))
              Positioned.fill(
                left: 110,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (r) => const LinearGradient(
                    colors: [Colors.transparent, Colors.black],
                    stops: [0.0, 0.55],
                  ).createShader(r),
                  child: Opacity(
                    opacity: 0.45,
                    child: PulsePhoto(
                      imageUrl: image,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorWidget: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x8803141F),
                      Colors.transparent,
                      Color(0xCC03141F),
                    ],
                    stops: [0.0, 0.4, 1.0],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!PulseEmbed.of(context))
                        const AppBackButton(onPhoto: true),
                      const Spacer(),
                      ValueListenableBuilder(
                        valueListenable: StoryFollows.follows,
                        builder: (context, _, _) {
                          final on = StoryFollows.isFollowing(event.incidentId);
                          return _followChip(context, on, theme);
                        },
                      ),
                      const SizedBox(width: 8),
                      Builder(
                        builder: (btnCtx) => _circleBtn(
                          Icons.ios_share_rounded,
                          tr('Share'),
                          () => sharePulse(btnCtx, [
                            event.name,
                            widget.dates,
                            venue,
                          ], incidentId: event.incidentId),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  pulseEdStatusPill(
                    statusLabel,
                    color: isEnded ? theme.secondary : theme.accent,
                    background: isEnded
                        ? theme.secondary.withValues(alpha: 0.22)
                        : theme.heroPillBg,
                    textColor: isEnded
                        ? const Color(0xFFFDE68A)
                        : theme.heroPillText,
                    dot: isLive,
                  ),
                  const SizedBox(height: 10),
                  Text.rich(
                    TextSpan(
                      text: head,
                      children: [
                        if (year != null)
                          TextSpan(
                            text: ' ${year.group(1)}',
                            style: TextStyle(color: theme.accent),
                          ),
                      ],
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: pulseEdSerif(27, color: Colors.white, height: 1.12),
                  ),
                  if ((event.tagline ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      event.tagline!.trim(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        13.5,
                        color: Colors.white.withValues(alpha: 0.88),
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (widget.dates.isNotEmpty || venue != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (widget.dates.isNotEmpty)
                          _metaItem(Icons.calendar_month_rounded, widget.dates),
                        if (venue != null)
                          _metaItem(Icons.location_on_rounded, venue),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaItem(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: Colors.white70),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: pulseEdSans(12, color: Colors.white.withValues(alpha: 0.85)),
        ),
      ),
    ],
  );

  Widget _followChip(BuildContext context, bool on, PulseTheme theme) =>
      Semantics(
        button: true,
        label: on ? tr('Unfollow this story') : tr('Follow this story'),
        child: Material(
          key: FollowStoryButton.buttonKey,
          color: on ? theme.accent : const Color(0x66000000),
          shape: StadiumBorder(
            side: BorderSide(
              color: on ? theme.accent : Colors.white30,
              width: 1,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => toggleFollow(context, pulseArticle(event)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    on
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    size: 16,
                    color: on ? theme.onAccent : Colors.white,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    on ? tr('Following') : tr('Follow'),
                    style: pulseEdSans(
                      12,
                      color: on ? theme.onAccent : Colors.white,
                      weight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _circleBtn(IconData icon, String label, VoidCallback onTap) => Tooltip(
    message: label,
    child: Material(
      color: const Color(0x66000000),
      shape: const CircleBorder(side: BorderSide(color: Colors.white24)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: 38,
          child: Icon(icon, size: 18, color: Colors.white),
        ),
      ),
    ),
  );

  List<Widget> _dossierSections(
    BuildContext context,
    AsyncSnapshot<List<NewsArticle>> snap,
    PulseTheme theme,
  ) {
    final why = PulseEditorialFallback.hookFor(event);
    final outcomes = _outcomes;
    final focus = _list('focus').where((f) => f['label'] != null).toList();
    final highlights = _list(
      'highlights',
    ).where((h) => h['value'] != null).toList();
    final countries = _membersAndGuests;

    final out = <Widget>[];
    void addGap(Widget? w) {
      if (w == null) return;
      if (out.isNotEmpty) out.add(const SizedBox(height: 18));
      out.add(w);
    }

    // 1. "Why This Summit Matters" editorial hook
    if (why != null && why.isNotEmpty) {
      addGap(_whyCard(context, why, theme));
    }

    // 2. If concluded with outcomes, promote "What Was Decided" right to top!
    if (outcomes.isNotEmpty) {
      addGap(_outcomesCard(context, outcomes, theme));
    }

    // 3. Optional highlights (if present)
    if (highlights.isNotEmpty) {
      addGap(_highlightsGrid(context, highlights, theme));
    }

    // 4. Scannable 2-column Key Focus Areas
    if (focus.isNotEmpty) {
      addGap(_focusGrid(context, focus, theme));
    }

    // 5. Latest Developments
    addGap(_storiesStrip(context, snap, theme));

    // 6. Interactive Who's In The Room
    if (countries.isNotEmpty) {
      addGap(_countriesSection(context, countries, theme));
    }

    // 7. Key Moments timeline (compact, expandable)
    addGap(_momentsSection(context, snap.data ?? const [], theme));

    return out;
  }

  Widget _whyCard(BuildContext context, String text, PulseTheme theme) {
    final c = civicColors(context);
    return pulseEdCard(
      context,
      leftAccent: theme.secondary,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('WHY THIS MATTERS').toUpperCase(),
            style: pulseEdSans(
              10.5,
              color: theme.secondary,
              weight: FontWeight.w800,
              letterSpacing: 0.8,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          Text(text, style: pulseEdSans(13.5, color: c.ink, height: 1.44)),
        ],
      ),
    );
  }

  Widget _outcomesCard(
    BuildContext context,
    List<String> outcomes,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final visible = _showAllOutcomes ? outcomes : outcomes.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Summit Results'),
          accent: theme.secondary,
        ),
        pulseEdCard(
          context,
          background: theme.secondary.withValues(alpha: 0.08),
          borderColor: theme.secondary.withValues(alpha: 0.35),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, o) in visible.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: theme.secondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        o,
                        style: pulseEdSans(
                          13.5,
                          color: c.ink,
                          weight: FontWeight.w500,
                          height: 1.38,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (outcomes.length > 4) ...[
                const SizedBox(height: 10),
                InkWell(
                  onTap: () =>
                      setState(() => _showAllOutcomes = !_showAllOutcomes),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      _showAllOutcomes
                          ? tr('Show fewer outcomes')
                          : '${tr('Show all')} ${outcomes.length} ${tr('outcomes')} →',
                      style: pulseEdSans(
                        12.5,
                        color: theme.secondary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _highlightsGrid(
    BuildContext context,
    List<Map<dynamic, dynamic>> highlights,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final items = highlights.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Key Highlights'),
          accent: theme.accent,
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.05,
          children: [
            for (final h in items)
              pulseEdCard(
                context,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${h['value']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        18,
                        color: theme.accent,
                        weight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    if (h['label'] != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${h['label']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: pulseEdSans(11.5, color: c.inkSoft, height: 1.2),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _focusGrid(
    BuildContext context,
    List<Map<dynamic, dynamic>> focus,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final items = focus.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Key Focus Areas'),
          accent: theme.accent,
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in items)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _icons[f['icon']] ?? Icons.star_rounded,
                      size: 16,
                      color: theme.accent,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        '${f['label']}',
                        style: pulseEdSans(
                          12.5,
                          color: c.ink,
                          weight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _countriesSection(
    BuildContext context,
    List<(Map<dynamic, dynamic>, bool)> all,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final hasGuests = all.any((e) => e.$2);
    final filtered = switch (_countryFilter) {
      'members' => all.where((e) => !e.$2).toList(),
      'guests' => all.where((e) => e.$2).toList(),
      _ => all,
    };
    const cap = 12;
    final visible = _showAllCountries ? filtered : filtered.take(cap).toList();
    final hiddenCount = filtered.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: pulseEdSectionHeader(
                context,
                '${event.type == 'Sports' ? tr('Teams') : tr('Participating Countries')} · ${all.length}',
                accent: theme.accent,
              ),
            ),
          ],
        ),
        if (hasGuests) ...[
          Row(
            children: [
              for (final (id, label) in [
                ('all', '${tr('All')} (${all.length})'),
                ('members', tr('Members')),
                ('guests', tr('Guests')),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6, bottom: 10),
                  child: Material(
                    color: _countryFilter == id ? theme.accent : c.surface2,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => setState(() {
                        _countryFilter = id;
                        _showAllCountries = false;
                      }),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        child: Text(
                          label,
                          style: pulseEdSans(
                            11.5,
                            color: _countryFilter == id
                                ? theme.onAccent
                                : c.inkSoft,
                            weight: FontWeight.w700,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final (country, guest) in visible)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: guest
                        ? theme.secondary.withValues(alpha: 0.45)
                        : c.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if ('${country['flag'] ?? ''}'.isNotEmpty) ...[
                      Text(
                        '${country['flag']}',
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      '${country['name']}',
                      style: pulseEdSans(
                        12,
                        color: c.ink,
                        weight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                    if (guest) ...[
                      const SizedBox(width: 5),
                      Text(
                        tr('Guest'),
                        style: pulseEdSans(
                          10.5,
                          color: theme.secondary,
                          weight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            if (hiddenCount > 0)
              InkWell(
                onTap: () => setState(() => _showAllCountries = true),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    trf('+{n} more', {'n': '$hiddenCount'}),
                    style: pulseEdSans(
                      12,
                      color: theme.accent,
                      weight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _storiesStrip(
    BuildContext context,
    AsyncSnapshot<List<NewsArticle>> snap,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final all = snap.data ?? const <NewsArticle>[];
    final ordered = [
      ...all.where(PulseEvent.isKey),
      ...all.where((a) => !PulseEvent.isKey(a)),
    ].take(10).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(
          context,
          tr('Latest Developments'),
          accent: theme.accent,
          actionLabel: ordered.isEmpty ? null : tr('See All'),
          onAction: ordered.isEmpty ? null : widget.onSeeAll,
        ),
        if (snap.connectionState != ConnectionState.done)
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, _) => ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 230,
                  child: PhotoLoading(ground: c.surface2),
                ),
              ),
            ),
          )
        else if (snap.hasError && widget.onRetry != null)
          Center(
            child: TextButton(
              onPressed: widget.onRetry,
              child: Text(
                tr('Could not load the stories. Try again'),
                style: pulseEdSans(13, color: theme.accent),
              ),
            ),
          )
        else if (ordered.isEmpty)
          pulseEdCard(
            context,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
            child: Text(
              tr('No updates yet.'),
              textAlign: TextAlign.center,
              style: pulseEdSans(13, color: c.inkSoft),
            ),
          )
        else
          SizedBox(
            height: 206,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: ordered.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) =>
                  _storyCard(context, ordered, i, theme),
            ),
          ),
      ],
    );
  }

  Widget _storyCard(
    BuildContext context,
    List<NewsArticle> list,
    int i,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final a = list[i];
    final image = a.imageUrl ?? a.thumbnailUrl;
    final when = a.displayTime;
    final key = PulseEvent.isKey(a);
    final blank = ColoredBox(
      color: c.surface2,
      child: Center(
        child: Icon(Icons.newspaper_rounded, color: c.inkFaint, size: 28),
      ),
    );
    return SizedBox(
      width: 236,
      child: pulseEdCard(
        context,
        padding: EdgeInsets.zero,
        onTap: () => widget.onOpen(list, i),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 102,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image == null
                      ? blank
                      : CachedNetworkImage(
                          imageUrl: image,
                          fit: BoxFit.cover,
                          memCacheWidth: 600,
                          errorWidget: (_, _, _) => blank,
                        ),
                  if (key)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: theme.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tr('Top Story').toUpperCase(),
                          style: pulseEdSans(
                            9.5,
                            color: theme.onAccent,
                            weight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      a.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        13,
                        color: c.ink,
                        weight: FontWeight.w700,
                        height: 1.28,
                      ),
                    ),
                    Text(
                      [
                        if (a.source.isNotEmpty) a.source,
                        if (when != null)
                          DateFormat('d MMM').format(when.toLocal()),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(11, color: c.inkSoft),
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

  Widget? _momentsSection(
    BuildContext context,
    List<NewsArticle> stories,
    PulseTheme theme,
  ) {
    final c = civicColors(context);
    final (:title, list: moments) = pulseMoments(event, stories, limit: null);
    if (moments.isEmpty) return null;
    const cap = 5;
    final visible = _showAllMoments ? moments : moments.take(cap).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pulseEdSectionHeader(context, title, accent: theme.accent),
        pulseEdCard(
          context,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, m) in visible.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        m.date.isEmpty ? '—' : m.date,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: pulseEdSans(
                          10.5,
                          color: theme.accent,
                          weight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.text,
                        style: pulseEdSans(13.5, color: c.ink, height: 1.38),
                      ),
                    ),
                  ],
                ),
              ],
              if (moments.length > cap) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () =>
                      setState(() => _showAllMoments = !_showAllMoments),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      _showAllMoments
                          ? tr('Show less')
                          : '${tr('Show all')} ${moments.length} ${tr('moments')} →',
                      style: pulseEdSans(
                        12.5,
                        color: theme.accent,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Preserves server-driven `details.pages` swipe layout when configured.
  List<Widget> _customPages(
    BuildContext context,
    AsyncSnapshot<List<NewsArticle>> snap,
    PulseTheme theme,
  ) {
    if (event.pages.isEmpty) return const [];
    final out = <Widget>[];
    for (final names in event.pages) {
      final sections = <Widget>[];
      for (final name in names) {
        final w = switch (name) {
          'highlights' =>
            _list('highlights').isEmpty
                ? null
                : _highlightsGrid(context, _list('highlights'), theme),
          'focus' =>
            _list('focus').isEmpty
                ? null
                : _focusGrid(context, _list('focus'), theme),
          'stories' => _storiesStrip(context, snap, theme),
          'countries' =>
            _membersAndGuests.isEmpty
                ? null
                : _countriesSection(context, _membersAndGuests, theme),
          'moments' => _momentsSection(context, snap.data ?? const [], theme),
          _ => null,
        };
        if (w != null) {
          if (sections.isNotEmpty) sections.add(const SizedBox(height: 16));
          sections.add(w);
        }
      }
      if (sections.isNotEmpty) {
        out.add(
          SingleChildScrollView(
            key: PageStorageKey(names.join(',')),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: sections,
            ),
          ),
        );
      }
    }
    return out;
  }

  /// Lightweight, zero-clutter 1-screen Snapshot Card inside For You feed.
  Widget _inFeedCard(BuildContext context, PulseTheme theme) {
    final c = civicColors(context);
    final pad = MediaQuery.viewPaddingOf(context);
    final hook = PulseEditorialFallback.hookFor(event);
    final outcomes = _outcomes;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: c.bg,
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                theme.heroGradient.first.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark
                      ? 0.92
                      : 0.14,
                ),
                c.bg,
              ],
              stops: const [0.0, 0.45],
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, pad.top + 18, 18, pad.bottom + 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    pulseEdStatusPill(
                      'PULSE · ${theme.kicker}',
                      color: theme.accent,
                      dot: event.status == 'Ongoing',
                    ),
                    const Spacer(),
                    if (widget.dates.isNotEmpty)
                      Text(
                        widget.dates,
                        style: pulseEdSans(
                          11.5,
                          color: c.inkSoft,
                          weight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  event.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: pulseEdSerif(28, color: c.ink, height: 1.12),
                ),
                if (hook != null && hook.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    hook,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: pulseEdSans(14, color: c.inkSoft, height: 1.42),
                  ),
                ],
                if (outcomes.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  pulseEdCard(
                    context,
                    leftAccent: theme.secondary,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      outcomes.first,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        13,
                        color: c.ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Expanded(
                  child: FutureBuilder<List<NewsArticle>>(
                    future: widget.news,
                    builder: (context, snap) {
                      final items = (snap.data ?? const <NewsArticle>[])
                          .take(2)
                          .toList();
                      if (items.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('LATEST ON THIS PULSE').toUpperCase(),
                            style: pulseEdSans(
                              10.5,
                              color: c.inkSoft,
                              weight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final (i, a) in items.indexed) ...[
                            if (i > 0) const SizedBox(height: 8),
                            pulseEdCard(
                              context,
                              padding: const EdgeInsets.all(12),
                              onTap: () => widget.onOpen(items, i),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: pulseEdSans(
                                      13.5,
                                      color: c.ink,
                                      weight: FontWeight.w700,
                                      height: 1.3,
                                    ),
                                  ),
                                  if (a.source.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      a.source,
                                      style: pulseEdSans(11, color: c.inkFaint),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => openPulseEvent(context, event),
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.accent,
                          foregroundColor: theme.onAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          '${tr('Open Full Dossier')} →',
                          style: pulseEdSans(
                            13.5,
                            color: theme.onAccent,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder(
                      valueListenable: StoryFollows.follows,
                      builder: (context, _, _) {
                        final on = StoryFollows.isFollowing(event.incidentId);
                        return OutlinedButton(
                          key: FollowStoryButton.buttonKey,
                          onPressed: () =>
                              toggleFollow(context, pulseArticle(event)),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: on ? theme.accent : c.border,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Icon(
                            on
                                ? Icons.notifications_active_rounded
                                : Icons.notifications_none_rounded,
                            size: 19,
                            color: on ? theme.accent : c.ink,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
