import 'package:flutter/material.dart';

import 'pulse_photo.dart';
import '../../news/presentation/photo_prefetch.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../data/pulse_event.dart';
import '../data/static_pulses.dart';
import 'election_outlook_pages.dart';
import 'major_events_page.dart';
import 'pulse_event_pages.dart';
import 'pulse_insight.dart';
import '../../../core/localization/app_localizations.dart';

TextStyle _sans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: 1.3,
);

TextStyle _serif(double size) =>
    GoogleFonts.lora(fontSize: size, fontWeight: FontWeight.w700, height: 1.2);

/// "The Pulse": the topic in focus as one insight card, then the rest as
/// clean, readable cards to scan. Every event is the server's.
class PulseView extends StatefulWidget {
  final VoidCallback onSoon;

  const PulseView({super.key, required this.onSoon});

  /// Kept for callers that reserve room for the page; the cards now size
  /// themselves to their words and the page scrolls.
  static const double minHeight = 540;

  @override
  State<PulseView> createState() => _PulseViewState();
}

class _PulseViewState extends State<PulseView> {
  AppColorScheme get c => civicColors(context);

  List<PulseEvent> _events = const [];
  bool _loading = true, _failed = false;

  /// The language the events on screen were asked for in.
  String? _language;

  /// What was last shown, for the next visit to draw at once while it asks
  /// again. Tied to the language and the loaders it was read with.
  static ({
    String language,
    Object loader,
    Object pageLoader,
    List<PulseEvent> events,
    PulsePageContent page,
  })?
  _last;

  void _remember() {
    final language = _language;
    if (language == null || _events.isEmpty) return;
    _last = (
      language: language,
      loader: PulseEvent.load,
      pageLoader: PulsePageContent.load,
      events: _events,
      page: _page,
    );
  }

  /// Loads the page, and loads it again when the reader changes language.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (language == _language) return;
    _language = language;
    final last = _last;
    if (last != null &&
        last.language == language &&
        identical(last.loader, PulseEvent.load) &&
        identical(last.pageLoader, PulsePageContent.load)) {
      _events = last.events;
      _page = last.page;
    }
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final loaded = await PulseEvent.load();
      // Static explainers live in the app; they join the server's list
      // just after the lead, or lead themselves where there is none.
      final events = [
        for (final e in loaded)
          if (!StaticPulses.isStatic(e.incidentId)) e,
      ];
      events.insertAll(events.isEmpty ? 0 : 1, StaticPulses.events);
      if (mounted) {
        setState(() => _events = events);
        _remember();
        prefetchPhotos(events.map((e) => pulsePhoto(e.picture)));
        _loadPage();
      }
    } catch (error) {
      debugPrint('Pulse events not loaded: $error');
      // The static Pulse needs no network, so the page is never empty.
      if (mounted) {
        setState(() {
          _events = StaticPulses.events;
          _failed = false;
        });
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  /// The database's first event: its `EventOrder` decides what leads.
  PulseEvent? get _lead => _events.firstOrNull;

  /// Every other Pulse-enabled event, in the server's order.
  List<PulseEvent> get _watching => _events.where((e) => e != _lead).toList();

  PulsePageContent _page = const PulsePageContent();

  Future<void> _loadPage() async {
    final page = await PulsePageContent.load();
    prefetchPhotos(page.images.map(pulsePhoto));
    if (!mounted) return;
    // A read that failed comes back empty: keep what is on screen.
    if (page.title == null && _page.title != null) return;
    setState(() => _page = page);
    _remember();
  }

  /// The event's own picture, wherever its card falls.
  String _image(PulseEvent e) => e.picture;

  void _open(PulseEvent event) => openPulseEvent(context, event);

  /// A picture from the database, else a plain ground, never a borrowed one.
  Widget _picture(String? url, {Alignment alignment = Alignment.center}) {
    final ground = ColoredBox(color: c.surface);
    if (url == null || !url.startsWith('http')) return ground;
    // Kept on the device, so a picture downloads once, not on every launch.
    return PulsePhoto(
      imageUrl: url,
      fit: BoxFit.cover,
      alignment: alignment,
      fadeInDuration: const Duration(milliseconds: 150),
      fadeOutDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => const _Shimmer(),
      errorWidget: (_, _, _) => ground,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ahead = _page.majorEvents.title != null;
    final pair = _page.manifestos.title != null || _page.schemes.title != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        PulseInsight.gutter,
        4,
        PulseInsight.gutter,
        24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(),
              const SizedBox(height: 18),
              if (_events.isEmpty)
                _noEvents()
              else ...[
                _feature(),
                if (_watching.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  const PulseInsightHeading(text: 'More pulses'),
                  for (final event in _watching) ...[
                    _row(event),
                    const SizedBox(height: 14),
                  ],
                ],
              ],
              if (ahead) ...[const SizedBox(height: 14), _ahead()],
              if (pair) ...[const SizedBox(height: 14), _pair()],
            ],
          ),
        ),
      ),
    );
  }

  /// In place of the events: their shapes while loading, then why there are
  /// none, with a way to ask again.
  Widget _noEvents() {
    if (_loading) {
      return Column(
        children: [
          for (var i = 0; i < 3; i++) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(PulseInsight.cardRadius),
              child: const AspectRatio(aspectRatio: 16 / 9, child: _Shimmer()),
            ),
            const SizedBox(height: 14),
          ],
        ],
      );
    }
    return PulseInsightCard(
      child: Column(
        children: [
          Icon(
            Icons.monitor_heart_outlined,
            size: 40,
            color: PulseInsight.soft(context),
          ),
          const SizedBox(height: 12),
          Text(
            _failed
                ? tr('Could not load the events. Try again')
                : tr('No events yet'),
            textAlign: TextAlign.center,
            style: PulseInsight.body(context, size: 15.5),
          ),
          if (_failed) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _load,
              style: FilledButton.styleFrom(
                minimumSize: const Size(160, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }

  /// "THE" spaced over a large "Pulse", its end in the accent, and a line on
  /// what the page is. Set at reading sizes and allowed to wrap.
  Widget _title() {
    final name = _page.highlight ?? '';
    final cut = name.length > 2 ? name.length - 2 : 0;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((_page.title ?? '').isNotEmpty)
            Text(
              (_page.title ?? '').toUpperCase(),
              style: _sans(
                11,
                color: c.inkSoft,
                weight: FontWeight.w700,
              ).copyWith(letterSpacing: 4, height: 1.2),
            ),
          if (name.isNotEmpty)
            Text.rich(
              TextSpan(
                text: name.substring(0, cut),
                children: [
                  TextSpan(
                    text: name.substring(cut),
                    style: TextStyle(color: PulseInsight.accent(context)),
                  ),
                ],
              ),
              style: _serif(42).copyWith(color: c.ink, height: 1.08),
            ),
          if ((_page.subtitle ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 3,
                  margin: const EdgeInsets.only(top: 8),
                  color: PulseInsight.accent(context),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _page.subtitle ?? '',
                    style: _sans(14.5, color: c.inkSoft).copyWith(height: 1.5),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Where the event stands today.
  (String, bool) _state(PulseEvent e) {
    final today = DateUtils.dateOnly(DateTime.now());
    final begins = e.start;
    final live =
        e.status == 'Ongoing' ||
        (begins != null &&
            !today.isBefore(begins) &&
            !today.isAfter(e.end ?? begins));
    if (e.status == 'Ended') return ('Ended', false);
    return (live ? 'Ongoing' : 'Upcoming', live);
  }

  Widget _pill(PulseEvent e) {
    final (state, live) = _state(e);
    return PulseInsightChip(
      text: tr(state).toUpperCase(),
      color: live
          ? const Color(0xFFD92D20)
          : state == 'Ended'
          ? c.inkSoft
          : c.highlight,
    );
  }

  /// The calendar line: when, and the seats. Empty where neither is known.
  String _facts(PulseEvent e, {String? when}) => [
    if (e.status == 'Ended') tr('Ended'),
    if ((when ?? e.when).isNotEmpty)
      e.details['tentative'] == true
          ? trf('Tentative {dates}', {'dates': e.when})
          : when ?? e.when,
    if (e.seats != null) trf('{n} Seats', {'n': '${e.seats}'}),
    if (e.developments > 0) '${e.developments} updates',
  ].join('  ·  ');

  /// The event's days, or "Starts Soon" in the month before them.
  String? _soonOr(PulseEvent e) {
    final begins = e.start;
    if (begins == null) return null;
    final days = begins.difference(DateUtils.dateOnly(DateTime.now())).inDays;
    return days > 0 && days <= 30 ? tr('Starts Soon') : null;
  }

  Widget _photo(PulseEvent e) {
    // A static Pulse has no photograph; it gets a calm panel, not a
    // borrowed picture or a broken one.
    if (e.details['static'] == true) {
      return ColoredBox(
        color: PulseInsight.accent(context).withValues(alpha: 0.14),
        child: Icon(
          e.details['staticIcon'] == 'parliament'
              ? Icons.account_balance_rounded
              : Icons.train_rounded,
          size: 52,
          color: PulseInsight.accent(context),
        ),
      );
    }
    final url = _image(e);
    if (!url.startsWith('http')) {
      return ColoredBox(
        color: c.surface2,
        child: Icon(
          Icons.newspaper_rounded,
          size: 40,
          color: PulseInsight.soft(context),
        ),
      );
    }
    return _picture(url);
  }

  /// The topic in focus, as the insight card its detail page opens with.
  Widget _feature() {
    final e = _lead!;
    final facts = _facts(e, when: _soonOr(e));
    return PulseInsightCard(
      padding: EdgeInsets.zero,
      onTap: () => _open(e),
      semanticLabel: '${e.name}. ${e.tagline ?? ''}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: PulseInsight.photoAspect, child: _photo(e)),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PulseInsight.cardPadding,
              16,
              PulseInsight.cardPadding,
              PulseInsight.cardPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _pill(e),
                const SizedBox(height: 12),
                Text(e.name, style: PulseInsight.headline(context, size: 27)),
                if ((e.tagline ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    e.tagline!.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: PulseInsight.standfirst(context),
                  ),
                ],
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        size: 17,
                        color: PulseInsight.soft(context),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          facts,
                          style: PulseInsight.meta(context)
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      'Open pulse',
                      style: _sans(
                        15,
                        color: PulseInsight.accent(context),
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 19,
                      color: PulseInsight.accent(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// One more pulse: a thumbnail, a headline and a two-line summary, at a
  /// size that can be scanned without squinting.
  Widget _row(PulseEvent e) {
    final facts = _facts(e);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final thumb = largeText ? 84.0 : 104.0;
    return PulseInsightCard(
      padding: const EdgeInsets.all(14),
      onTap: () => _open(e),
      semanticLabel: '${e.name}. ${e.tagline ?? ''}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(width: thumb, height: thumb, child: _photo(e)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _pill(e),
                const SizedBox(height: 8),
                Text(
                  e.name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    17.5,
                    color: c.ink,
                    weight: FontWeight.w700,
                  ).copyWith(height: 1.3),
                ),
                if ((e.tagline ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    e.tagline!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(14, color: c.inkSoft).copyWith(height: 1.45),
                  ),
                ],
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    facts,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: PulseInsight.meta(context)
                        .copyWith(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: PulseInsight.soft(context),
            ),
          ),
        ],
      ),
    );
  }

  /// The banner to all the year's major events.
  Widget _ahead() => PulseInsightCard(
    padding: const EdgeInsets.all(16),
    onTap: () => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MajorEventsPage())),
    semanticLabel: _page.majorEvents.title,
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 92,
            height: 92,
            child: _picture(_page.majorEvents.image),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((_page.majorEvents.tag ?? '').isNotEmpty)
                Row(
                  children: [
                    Icon(Icons.public, size: 16, color: c.inkSoft),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _page.majorEvents.tag ?? '',
                        style: _sans(
                          12.5,
                          color: c.inkSoft,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 4),
              Text(
                _page.majorEvents.title!,
                style: PulseInsight.headline(context, size: 22),
              ),
              if ((_page.majorEvents.subtitle ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  _page.majorEvents.subtitle ?? '',
                  style: _sans(14, color: c.inkSoft).copyWith(height: 1.45),
                ),
              ],
            ],
          ),
        ),
        Icon(
          Icons.arrow_forward_rounded,
          size: 22,
          color: PulseInsight.accent(context),
        ),
      ],
    ),
  );

  /// The manifestos, and the government's schemes.
  Widget _pair() {
    final manifestos = _page.manifestos, schemes = _page.schemes;
    final left = manifestos.title == null
        ? null
        : _link(
            manifestos.image,
            manifestos.title!,
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ManifestosPage(title: 'Party manifestos'),
              ),
            ),
          );
    final right = schemes.title == null
        ? null
        : _link(schemes.image, schemes.title!, widget.onSoon);
    if (left == null) return right!;
    if (right == null) return left;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Expanded(child: left),
        Expanded(child: right),
      ],
    );
  }

  Widget _link(String? image, String title, VoidCallback onTap) =>
      PulseInsightCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        semanticLabel: title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(aspectRatio: 16 / 10, child: _picture(image)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                title,
                style: PulseInsight.headline(context, size: 19),
              ),
            ),
          ],
        ),
      );
}

/// A light sweeping across the place of something still loading.
class _Shimmer extends StatefulWidget {
  const _Shimmer();

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final base = Color.lerp(c.surface, c.ink, 0.1)!;
    final light = Color.lerp(c.surface, c.ink, 0.35)!;
    return AnimatedBuilder(
      animation: _sweep,
      builder: (_, _) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(-3 + 4 * _sweep.value, -0.3),
            end: Alignment(-1 + 4 * _sweep.value, 0.3),
            colors: [base, light, base],
          ),
        ),
      ),
    );
  }
}
