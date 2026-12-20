import 'pulse_photo.dart';
import 'pulse_story_reader.dart';
import '../../../core/widgets/app_back_button.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../../news/domain/entities/news_article.dart';
import '../../news/presentation/widgets/story_timeline_sheet.dart';
import '../data/pulse_event.dart';
import '../../../core/localization/app_localizations.dart';
import 'event_page.dart';
import 'pulse_insight.dart';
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

/// Opens the page made for the event's type, or, for a topic with editorial
/// pages, the reader that has that page first. A type without a page of its own
/// gets the plain page, so a new type still opens something.
void openPulseEvent(BuildContext context, PulseEvent event) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      // A full-screen route hides the app's bottom menu, as the reader wants.
      fullscreenDialog: event.hasStory,
      builder: (context) => pulseEventPage(event),
    ),
  );
}

/// What opens for a topic: its reader when it has editorial pages, else its dashboard.
Widget pulseEventPage(PulseEvent event) =>
    event.hasStory ? PulseStoryReader(event: event) : pulseDashboardPage(event);

/// The topic's own dashboard, the first page of its reader; the feed also
/// draws it between its stories. A Summit-type Pulse (G20, BRICS, every
/// future summit) always opens on the summit template; a state election
/// on its own page; everything else on the plain event page.
Widget pulseDashboardPage(PulseEvent event) => switch (event.type) {
  'StateElection' => StateElectionPage(event: event),
  'Summit' => EventPage(event: event, layout: EventLayout.summit),
  _ => EventPage(event: event),
};

/// The story so far, in the pop-up sheet.
void openPulseTimeline(BuildContext context, PulseEvent event) =>
    showStoryTimeline(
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

const _navy = Color(0xFF0B2A5B);
const _blue = Color(0xFF1D4ED8);

Future<void> _open(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// A parliament sitting or the Union Budget: when it runs, day by day, what is
/// expected and where to follow it. One page for both; every section comes from
/// the event's data and is left out where there is none.
class ParliamentSessionPage extends StatelessWidget {
  final PulseEvent event;
  final String label;

  const ParliamentSessionPage({
    super.key,
    required this.event,
    this.label = 'Parliament Session',
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<SessionInfo?>(
    future: SessionInfo.file(event.incidentId),
    builder: (context, snapshot) =>
        _body(context, snapshot.data ?? event.session),
  );

  Widget _body(BuildContext context, SessionInfo info) {
    final start = event.start, end = event.end;
    final today = DateUtils.dateOnly(DateTime.now());
    String left() {
      if (end == null) return 'TBA';
      final days = DateUtils.dateOnly(end).difference(today).inDays;
      return days < 0 ? '0' : '$days';
    }

    final hasBills = info.bills.isNotEmpty || (info.billCount ?? 0) > 0;
    return _EventPage(
      event: event,
      accent: _blue,
      label: label,
      switcher: true,
      heroImage: info.heroImage,
      overlay: _Facts([
        (
          Icons.event_available_rounded,
          start == null ? 'TBA' : DateFormat('MMM d').format(start),
          'Starts',
        ),
        (
          Icons.flag_rounded,
          end == null ? 'TBA' : DateFormat('MMM d').format(end),
          'Ends',
        ),
        (Icons.schedule_rounded, left(), 'Days Left'),
      ]),
      sections: [
        if (info.highlights.isNotEmpty) ...[
          _Highlights(
            info,
            event.imageUrl,
            event.fallbackImage,
            () => openPulseTimeline(context, event),
          ),
        ],
        if (hasBills || info.watch.isNotEmpty) ...[_BillsAndWatch(info)],
        if (info.liveUrl case final url?) ...[
          _LiveBanner(
            url: url,
            title: info.liveLabel ?? 'Follow Live Updates',
            note: info.liveNote,
          ),
        ],
      ],
    );
  }
}

/// The sessions the server lists, to move between them.
Future<void> _pickSession(BuildContext context, PulseEvent current) async {
  final c = civicColors(context);
  final List<PulseEvent> all;
  try {
    all = (await PulseEvent.load())
        .where((e) => e.type == 'ParliamentSession' || e.type == 'UnionBudget')
        .toList();
  } catch (_) {
    return;
  }
  if (!context.mounted || all.length < 2) return;
  final chosen = await showModalBottomSheet<PulseEvent>(
    context: context,
    backgroundColor: c.surface,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SizedBox(
        height: 430,
        child: PulseDetailPager(
          pages: [
            for (final chunk in pulseChunks(all, 6))
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 62),
                child: Column(
                  children: [
                    for (final e in chunk)
                      Expanded(
                        child: ListTile(
                          title: Text(
                            e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(15, weight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${e.when} · ${e.status}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(12, color: c.inkSoft),
                          ),
                          trailing: e.incidentId == current.incidentId
                              ? const Icon(Icons.check_rounded, color: _blue)
                              : null,
                          onTap: () => Navigator.of(sheet).pop(e),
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
  if (chosen == null || chosen.incidentId == current.incidentId) return;
  if (!context.mounted) return;
  Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      builder: (_) => ParliamentSessionPage(
        event: chosen,
        label: chosen.type == 'UnionBudget'
            ? 'Union Budget'
            : 'Parliament Session',
      ),
    ),
  );
}

/// A card's title row: icon, name and, where there is somewhere to go, a link.
class _CardHead extends StatelessWidget {
  final IconData icon;
  final String title;
  const _CardHead(this.icon, this.title);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: _blue, size: 22),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          style: _sans(
            16,
            color: civicColors(context).ink,
            weight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );
}

class _Highlights extends StatelessWidget {
  final SessionInfo info;
  final String? eventImage;
  final String fallback;
  final VoidCallback onTap;

  const _Highlights(this.info, this.eventImage, this.fallback, this.onTap);

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final url = info.highlightImage ?? eventImage;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _CardHead(Icons.campaign_rounded, 'Key Highlights'),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 9,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: 120,
                        child: url == null
                            ? Image.asset(fallback, fit: BoxFit.cover)
                            : PulsePhoto(
                                imageUrl: url,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) =>
                                    Image.asset(fallback, fit: BoxFit.cover),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 11,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final (i, h)
                            in info.highlights.take(4).indexed) ...[
                          if (i > 0) Divider(color: c.border, height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: _blue,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  h.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: _sans(
                                    14.5,
                                    color: c.ink,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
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

/// "Bills at a Glance" beside "What to Watch".
class _BillsAndWatch extends StatelessWidget {
  final SessionInfo info;

  const _BillsAndWatch(this.info);

  Widget _button(String text, VoidCallback onTap, {bool outlined = true}) =>
      Material(
        color: outlined ? Colors.transparent : _blue.withValues(alpha: 0.1),
        shape: StadiumBorder(
          side: outlined ? const BorderSide(color: _blue) : BorderSide.none,
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
            child: FittedBox(
              child: Text(
                '$text →',
                style: _sans(13.5, color: _blue, weight: FontWeight.w800),
              ),
            ),
          ),
        ),
      );

  void _details(BuildContext context) {
    final c = civicColors(context);
    final compact = MediaQuery.sizeOf(context).height < 730;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: PulseDetailPager(
            pages: [
              for (final chunk in pulseChunks(info.bills, compact ? 5 : 7))
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 62),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bills at a Glance', style: _serif(21)),
                      const SizedBox(height: 8),
                      for (final b in chunk)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    b.name,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: _sans(
                                      15.5,
                                      weight: FontWeight.w700,
                                    ).copyWith(height: 1.4),
                                  ),
                                ),
                                if (b.status != null)
                                  Text(
                                    b.status!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _sans(13.5, color: c.inkSoft),
                                  ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final count = info.billCount ?? info.bills.length;
    final bills = _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHead(Icons.description_rounded, 'Bills at a Glance'),
          if (count > 0) ...[
            const SizedBox(height: 14),
            Text(
              '$count${info.bills.length < count ? '+' : ''}',
              style: _sans(30, color: c.ink, weight: FontWeight.w800),
            ),
            Text(
              info.billLabel ?? (count == 1 ? 'Bill listed' : 'Bills listed'),
              style: _sans(13, color: c.inkSoft),
            ),
          ],
          if (info.bills.isNotEmpty) ...[
            const SizedBox(height: 14),
            _button('View Details', () => _details(context)),
          ],
        ],
      ),
    );
    final watch = _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHead(Icons.groups_rounded, 'What to Watch'),
          for (final w in info.watch.take(5)) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle_rounded, size: 18, color: _blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    w,
                    style: _sans(
                      14.5,
                      color: c.ink,
                      weight: FontWeight.w600,
                    ).copyWith(height: 1.45),
                  ),
                ),
              ],
            ),
          ],
          if (info.watchUrl case final url?) ...[
            const SizedBox(height: 14),
            _button('Learn More', () => _open(url), outlined: false),
          ],
        ],
      ),
    );
    final hasBills = count > 0 || info.bills.isNotEmpty;
    if (!hasBills) return watch;
    if (info.watch.isEmpty) return bills;
    return LayoutBuilder(
      builder: (context, room) {
        // Side by side only where both can be read; stacked otherwise.
        if (room.maxWidth < 340 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [bills, watch],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Expanded(child: bills),
              Expanded(child: watch),
            ],
          ),
        );
      },
    );
  }
}

class _LiveBanner extends StatelessWidget {
  final String url, title;
  final String? note;

  const _LiveBanner({required this.url, required this.title, this.note});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
    decoration: BoxDecoration(
      color: _navy,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.bar_chart_rounded, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: _sans(
                  15.5,
                  color: Colors.white,
                  weight: FontWeight.w800,
                ),
              ),
              if (note != null)
                Text(
                  note!,
                  style: _sans(13, color: _nightSoft).copyWith(height: 1.45),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: () => _open(url),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _navy,
            padding: const EdgeInsets.symmetric(horizontal: 14),
          ),
          child: Text(
            'Go to Live →',
            style: _sans(13.5, color: _navy, weight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

/// What every type's page shares: the picture and name, its own sections, and
/// the latest developments.
class _EventPage extends StatefulWidget {
  final PulseEvent event;
  final Color accent;
  final String label;
  final List<Widget> sections;

  /// Whether the header offers the other sessions.
  final bool switcher;

  /// A picture for the header in place of the event's own.
  final String? heroImage;

  /// A card laid over the picture's lower edge.
  final Widget? overlay;

  const _EventPage({
    required this.event,
    required this.accent,
    required this.label,
    this.sections = const [],
    this.switcher = false,
    this.heroImage,
    this.overlay,
  });

  @override
  State<_EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<_EventPage> {
  AppColorScheme get c => civicColors(context);

  late Future<List<NewsArticle>> _news = PulseEvent.news(
    widget.event.incidentId,
  );

  void _retryNews() => setState(() {
    _news = PulseEvent.news(widget.event.incidentId);
  });

  PulseEvent get event => widget.event;

  void _story() => openPulseTimeline(context, event);

  // Like every Pulse detail page: one screen per page, no scrolling at
  // the default text size. The hero is page one, each section its own
  // page, developments chunked across pages. Only large accessibility
  // text scrolls (see PulseDetailPager).
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: c.bg,
    body: FutureBuilder<List<NewsArticle>>(
      future: _news,
      builder: (context, snap) => PulseDetailPager(pages: _pages(snap)),
    ),
  );

  List<Widget> _pages(AsyncSnapshot<List<NewsArticle>> snap) {
    final compact = MediaQuery.sizeOf(context).height < 730;
    final bottom = MediaQuery.viewPaddingOf(context).bottom + 62;
    final items = snap.data ?? const <NewsArticle>[];
    return [
      // Page one: the hero, with its facts card over the lower edge.
      Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(child: _hero(context)),
                  if (widget.overlay case final over?)
                    Positioned(left: 14, right: 14, bottom: -46, child: over),
                ],
              ),
            ),
            if (widget.overlay != null) const SizedBox(height: 58),
          ],
        ),
      ),
      for (final section in widget.sections)
        Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            MediaQuery.viewPaddingOf(context).top + 14,
            14,
            bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(child: section),
              const Spacer(),
            ],
          ),
        ),
      if (!widget.switcher) ...[
        if (snap.connectionState != ConnectionState.done ||
            snap.hasError ||
            items.isEmpty)
          _latestPage(const [], state: snap)
        else
          for (final chunk in pulseChunks(
            items.take(compact ? 8 : 10).toList(),
            compact ? 4 : 5,
          ))
            _latestPage(chunk),
      ],
    ];
  }

  /// One page of developments, with the way on to the full story.
  Widget _latestPage(
    List<NewsArticle> chunk, {
    AsyncSnapshot<List<NewsArticle>>? state,
  }) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom + 62;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        MediaQuery.viewPaddingOf(context).top + 14,
        14,
        bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Heading('Latest developments'),
          Expanded(
            child: state != null
                ? Center(
                    child: state.connectionState != ConnectionState.done
                        ? const CircularProgressIndicator()
                        : state.hasError
                        ? TextButton(
                            onPressed: _retryNews,
                            child: Text(
                              tr('Could not load the stories. Try again'),
                            ),
                          )
                        : Text(
                            'No developments to show yet.',
                            style: _sans(
                              14.5,
                              color: c.inkSoft,
                            ).copyWith(height: 1.5),
                          ),
                  )
                : _Card(
                    child: Column(
                      children: [
                        for (final (i, article) in chunk.indexed) ...[
                          if (i > 0) Divider(color: c.border, height: 18),
                          Expanded(
                            child: InkWell(
                              onTap: _story,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 8,
                                    color: widget.accent,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            article.title,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: _sans(
                                              15.5,
                                              weight: FontWeight.w600,
                                            ).copyWith(height: 1.45),
                                          ),
                                        ),
                                        if (article.displayTime case final at?)
                                          Text(
                                            DateFormat('MMM d')
                                                .format(at.toLocal()),
                                            style: _sans(13, color: c.inkSoft),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _story,
            style: FilledButton.styleFrom(
              backgroundColor: widget.accent,
              foregroundColor: c.onAccent,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: const Icon(Icons.timeline_rounded),
            label: Text(
              'Full story so far · ${event.developments} updates',
              style: _sans(14.5, color: c.onAccent, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  /// The session pages' header: title bar, session pill, then the name large.
  Widget _hero(BuildContext context) =>
      widget.switcher ? _sessionHero(context) : _plainHero(context);

  Widget _sessionHero(BuildContext context) {
    final fallback = event.fallbackImage;
    final url = widget.heroImage ?? event.imageUrl;
    final top = MediaQuery.viewPaddingOf(context).top;
    final big = event.isParliament ? 'Parliament\n${event.title}' : event.title;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Stack(
        children: [
          Positioned.fill(
            child: url == null
                ? Image.asset(fallback, fit: BoxFit.cover)
                : PulsePhoto(
                    imageUrl: url,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
                        Image.asset(fallback, fit: BoxFit.cover),
                  ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xE60B2A5B),
                    Color(0x990B2A5B),
                    Color(0x330B2A5B),
                  ],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, top + 2, 16, 52),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppBackButton(onPhoto: true),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        widget.label,
                        style: _serif(17).copyWith(color: Colors.white),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _pickSession(context, event),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white70),
                          color: Colors.white12,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_month_outlined,
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              event.title,
                              style: _sans(
                                12,
                                color: Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Container(width: 40, height: 1.5, color: _gold),
                const SizedBox(height: 6),
                Text(
                  event.name.toUpperCase(),
                  style: _sans(
                    11,
                    color: _gold,
                    weight: FontWeight.w500,
                  ).copyWith(letterSpacing: 1.6),
                ),
                const SizedBox(height: 6),
                Text(
                  big,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _serif(29).copyWith(color: Colors.white, height: 1.1),
                ),
                if (event.tagline case final line?) ...[
                  const SizedBox(height: 10),
                  Text(
                    line,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      13,
                      color: Colors.white,
                      weight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _plainHero(BuildContext context) {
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
                : PulsePhoto(
                    imageUrl: url,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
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
                Row(
                  children: [
                    AppBackButton(onPhoto: true),
                    const Spacer(),
                    if (widget.switcher)
                      ActionChip(
                        onPressed: () => _pickSession(context, event),
                        backgroundColor: const Color(0x99000000),
                        side: BorderSide.none,
                        label: Text(
                          event.title,
                          style: _sans(12, color: Colors.white),
                        ),
                        avatar: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                  ],
                ),
                const Spacer(),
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
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _serif(27).copyWith(color: Colors.white),
                ),
                if (event.tagline case final line?) ...[
                  const SizedBox(height: 4),
                  Text(
                    line,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(15, color: _nightSoft).copyWith(height: 1.5),
                  ),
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
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: _night.withValues(alpha: 0.8),
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: _sans(12, color: color, weight: FontWeight.w700),
    ),
  );
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 0, 8),
    child: Text(text, style: _serif(21)),
  );
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Color.alphaBlend(_blue.withValues(alpha: 0.04), c.surface),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141D4ED8),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// The few figures that matter, on a dark band over the picture.
class _Facts extends StatelessWidget {
  final List<(IconData, String, String)> facts;

  const _Facts(this.facts);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    decoration: BoxDecoration(
      color: _navy,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white24),
    ),
    child: IntrinsicHeight(
      child: Row(
        children: [
          for (final (i, (icon, value, label)) in facts.indexed) ...[
            if (i > 0) const VerticalDivider(color: Colors.white24, width: 1),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: _gold, size: 26),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          value,
                          style: _sans(
                            17,
                            color: i == facts.length - 1 ? _gold : Colors.white,
                            weight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          label,
                          style: _sans(
                            11,
                            color: i == facts.length - 1 ? _gold : _nightSoft,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
