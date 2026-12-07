import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../data/pulse_event.dart';
import 'pulse_category_page.dart';
import 'pulse_data.dart';
import 'pulse_event_pages.dart';

/// What lies on a photograph keeps these in both themes.
const _night = Color(0xFF04151C);
const _nightSoft = Color(0xFFC3CEDD);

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

/// "The Pulse" on one screen: the topics, the session in focus taking whatever
/// room is left, and the things to watch. Every event is the server's.
class PulseView extends StatefulWidget {
  final VoidCallback onSoon;

  const PulseView({super.key, required this.onSoon});

  /// The least height the page is laid out in; a shorter room, or very large
  /// text, scrolls rather than squeezes.
  static const double minHeight = 540;

  @override
  State<PulseView> createState() => _PulseViewState();
}

class _PulseViewState extends State<PulseView> {
  AppColorScheme get c => civicColors(context);

  String _topic = 'Upcoming';
  List<PulseEvent> _events = const [];
  bool _loading = true, _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final events = await PulseEvent.load();
      if (mounted) setState(() => _events = events);
    } catch (error) {
      debugPrint('Pulse events not loaded: $error');
      if (mounted) setState(() => _failed = true);
    }
    if (mounted) setState(() => _loading = false);
  }

  /// In place of the events: their shapes while loading, then why there are
  /// none.
  Widget _noEvents() {
    if (_loading) {
      return Column(
        spacing: 10,
        children: [
          for (final flex in [5, 3, 3])
            Expanded(
              flex: flex,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.all(Radius.circular(18)),
                ),
                child: SizedBox.expand(),
              ),
            ),
        ],
      );
    }
    return Center(
      child: _failed
          ? TextButton(
              onPressed: _load,
              child: Text(
                'Could not load the events. Try again',
                style: _sans(13, color: c.accent),
              ),
            )
          : Text('No events yet', style: _sans(13, color: c.inkSoft)),
    );
  }

  /// The parliament session where there is one, else the first event.
  PulseEvent? get _lead =>
      _events.where((e) => e.isParliament).firstOrNull ?? _events.firstOrNull;

  static const _tints = [
    Color(0xFFC084D6),
    Color(0xFF2596BE),
    Color(0xFFC9A24B),
    Color(0xFFD1495B),
  ];

  WatchItem _item(PulseEvent e, int i) => WatchItem(
    e.imageUrl ?? e.fallbackImage,
    e.title,
    e.when,
    e.status,
    _tints[i % _tints.length],
    event: e,
  );

  List<WatchItem> get _watching {
    final chosen = _events
        .where((e) => e != _lead && e.status != 'Ended')
        .take(6);
    return [for (final (i, e) in chosen.indexed) _item(e, i)];
  }

  void _viewAll() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.bg,
      showDragHandle: true,
      builder: (sheet) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.75,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
          children: [
            Text('All Events', style: _serif(19)),
            const SizedBox(height: 10),
            for (final (i, e) in _events.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () {
                    Navigator.of(sheet).pop();
                    _open(e);
                  },
                  tileColor: c.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: _tints[i % _tints.length].withValues(alpha: 0.7),
                    ),
                  ),
                  title: Text(e.title, style: _serif(14)),
                  subtitle: Text(
                    '${e.when} · ${e.status} · ${e.developments} updates',
                    style: _sans(11.5, color: c.inkSoft),
                  ),
                  trailing: Icon(Icons.chevron_right, color: c.accent),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _open(PulseEvent event) => openPulseEvent(context, event);

  /// A picture from the server, or one shipped with the app.
  static Widget _picture(
    String image, {
    Alignment alignment = Alignment.center,
  }) => image.startsWith('http')
      ? Image.network(
          image,
          fit: BoxFit.cover,
          alignment: alignment,
          errorBuilder: (_, _, _) =>
              Image.asset('assets/pulse/election.jpg', fit: BoxFit.cover),
        )
      : Image.asset(image, fit: BoxFit.cover, alignment: alignment);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final text = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
      final height = math.max(room.maxHeight, PulseView.minHeight * text);
      // Sky above the circles for the artwork, given up first on short phones.
      final sky = ((height - 590 * text) * 0.5).clamp(0.0, 40.0);
      final watching = _watching;
      final tile = (height * 0.155).clamp(88.0, 118.0) * text;
      return SingleChildScrollView(
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _title(),
                SizedBox(height: sky),
                _topics(),
                const SizedBox(height: 12),
                if (_events.isEmpty)
                  Expanded(child: _noEvents())
                else ...[
                  Expanded(child: _session()),
                  _watchHeading(),
                  // Two to a row, and three where there are more than four.
                  for (final (row, (from, count)) in [
                    (0, watching.length > 5 ? 3 : 2),
                    (watching.length > 5 ? 3 : 2, watching.length > 4 ? 3 : 2),
                  ].indexed) ...[
                    if (row > 0) const SizedBox(height: 10),
                    SizedBox(
                      height: tile,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          for (var i = from; i < from + count; i++)
                            Expanded(
                              child: i < watching.length
                                  ? _watch(watching[i], narrow: count == 3)
                                  : const SizedBox(),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      );
    },
  );

  /// The page's name and what it is for, over the artwork's faded side.
  Widget _title() => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(width: 24, height: 3, color: c.accent),
        const SizedBox(height: 4),
        Text('The Pulse', style: _sans(26, weight: FontWeight.w800)),
        Text(
          'Major developments, what’s happening\nnow, and what’s ahead.',
          style: _sans(11.5, color: c.inkSoft),
        ),
      ],
    ),
  );

  /// How far each circle sits down the arc, which peaks at the middle.
  static const _drop = [20.0, 8.0, 0.0, 0.0, 8.0, 20.0];

  Widget _topics() => CustomPaint(
    painter: _ArcPainter(c.accent),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (icon, label, color)) in pulseTopics.indexed)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: _drop[i % _drop.length]),
              child: _circle(icon, label, color),
            ),
          ),
      ],
    ),
  );

  Widget _circle(IconData icon, String label, Color tint) {
    final color = Theme.of(context).brightness == Brightness.dark
        ? tint
        : Color.lerp(tint, Colors.black, 0.35)!;
    final on = _topic == label;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => _topic = label);
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PulseCategoryPage(
                category: label,
                icon: icon,
                color: color,
                events: _events,
              ),
            ),
          );
        },
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // Lit from above, solid enough to hide the arc behind.
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.alphaBlend(
                      color.withValues(alpha: on ? 0.55 : 0.34),
                      c.bg,
                    ),
                    c.bg,
                  ],
                ),
                border: Border.all(
                  color: color.withValues(alpha: on ? 1 : 0.7),
                  width: on ? 2 : 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: on ? 0.65 : 0.25),
                    blurRadius: on ? 18 : 10,
                  ),
                ],
              ),
              child: Icon(icon, color: color, size: 23),
            ),
            const SizedBox(height: 6),
            // One line each, shrunk where a narrow phone needs it.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: _sans(11, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  /// A photograph with the words over its foot.
  Widget _photo({
    required String image,
    required Color border,
    required List<double> stops,
    required Widget child,
    Alignment alignment = Alignment.center,
    Color foot = _night,
    required VoidCallback onTap,
  }) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      color: const Color(0xFF0A232D),
      boxShadow: [
        BoxShadow(color: border.withValues(alpha: 0.28), blurRadius: 12),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: border),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        _picture(image, alignment: alignment),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                foot.withValues(alpha: 0),
                foot.withValues(alpha: 0.82),
                foot.withValues(alpha: 0.97),
              ],
              stops: stops,
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: child,
            ),
          ),
        ),
      ],
    ),
  );

  DateTime? get _sessionStart => _lead?.start;
  DateTime? get _sessionEnd => _lead?.end;

  /// Where the session stands today, and the colour that says so.
  (String, Color) _sessionState() {
    final today = DateUtils.dateOnly(DateTime.now());
    final begins = _sessionStart;
    if (begins == null) return ('UPCOMING', c.highlight);
    final days = (begins.difference(today).inHours / 24).round();
    if (days > 1) return ('IN $days DAYS', c.highlight);
    if (days == 1) return ('TOMORROW', c.highlight);
    if (!today.isAfter(_sessionEnd ?? begins)) {
      return ('LIVE NOW', c.falseColor);
    }
    return ('ENDED', c.inkFaint);
  }

  /// The session in focus: its picture beside what it is and when.
  Widget _session() {
    final (state, color) = _sessionState();
    return Container(
      // A lit rim, brighter at two corners.
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.accent, c.border, c.highlight],
        ),
        boxShadow: [
          BoxShadow(color: c.accent.withValues(alpha: 0.35), blurRadius: 18),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [c.surface, c.surface],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => _open(_lead!),
            child: LayoutBuilder(
              builder: (context, card) {
                final photo = card.maxWidth * 0.38;
                final words = card.maxWidth - photo - 12;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    SizedBox(width: photo, child: _sessionPhoto()),
                    Expanded(
                      // Short rooms shrink the words together rather than cut.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          // A little wider than its room, so shrinking to fit the
                          // height still fills the width.
                          width: words * 1.14,
                          child: _sessionWords(state, color),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Parliament, with the days left counted across its foot.
  Widget _sessionPhoto() {
    final today = DateUtils.dateOnly(DateTime.now());
    final begins = _sessionStart;
    final days = begins == null
        ? 0
        : (begins.difference(today).inHours / 24).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _picture(_lead!.imageUrl ?? _lead!.fallbackImage),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xF204151C)],
                stops: [0.4, 1],
              ),
            ),
          ),
          if (days > 0)
            Positioned(
              left: 8,
              right: 8,
              bottom: 6,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$days',
                      style: _sans(
                        34,
                        color: const Color(0xFFF5B942),
                        weight: FontWeight.w800,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(5, 0, 0, 7),
                      child: Text(
                        days == 1 ? 'DAY\nTO GO' : 'DAYS\nTO GO',
                        style: _sans(
                          9.5,
                          color: Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sessionWords(String state, Color color) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withValues(alpha: 0.4), Colors.transparent],
              ),
              border: Border.all(color: color),
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8),
              ],
            ),
            child: Row(
              children: [
                Icon(Icons.event_rounded, size: 12, color: color),
                const SizedBox(width: 5),
                Text(
                  state.startsWith('IN ') || state == 'TOMORROW'
                      ? 'UPCOMING'
                      : state,
                  style: _sans(10, color: color, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.accent.withValues(alpha: 0.16),
              border: Border.all(color: c.accent.withValues(alpha: 0.7)),
            ),
            child: Icon(Icons.chevron_right_rounded, color: c.accent, size: 20),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(_lead!.title, style: _serif(19)),
      const SizedBox(height: 4),
      Text(_lead!.tagline ?? '', style: _sans(11.5, color: c.inkSoft)),
      const SizedBox(height: 8),
      _Timeline(
        start: _sessionStart,
        end: _sessionEnd,
        expected: _lead?.when ?? '',
        developments: _lead?.developments,
      ),
    ],
  );

  Widget _watchHeading() => Padding(
    padding: const EdgeInsets.fromLTRB(2, 8, 0, 4),
    child: Row(
      children: [
        Icon(Icons.visibility_rounded, color: c.accent, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'What to Watch',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _serif(17),
          ),
        ),
        TextButton(
          onPressed: _viewAll,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: Text(
            'View all →',
            style: _sans(12.5, color: c.accent, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  /// "Uttar Pradesh" rather than "Uttar Pradesh Assembly Election".
  static String _headline(WatchItem item) =>
      item.title.replaceFirst(' Assembly Election', '');

  static IconData _kind(String title) {
    if (title.contains('Election')) return Icons.how_to_vote_rounded;
    if (title.contains('Summit')) return Icons.public_rounded;
    if (title.contains('Budget')) return Icons.currency_rupee_rounded;
    if (title.contains('RBI')) return Icons.account_balance_rounded;
    return Icons.currency_rupee_rounded;
  }

  Widget _watch(WatchItem item, {bool narrow = false}) => _photo(
    image: item.image,
    border: item.color.withValues(alpha: 0.75),
    onTap: () => _open(item.event!),
    foot: Color.alphaBlend(item.color.withValues(alpha: 0.26), _night),
    stops: const [0, 0.55, 1],
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The mark of its kind shrinks away first on a short card.
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _night.withValues(alpha: 0.75),
                  border: Border.all(color: item.color),
                  boxShadow: [
                    BoxShadow(
                      color: item.color.withValues(alpha: 0.6),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Icon(_kind(item.title), size: 13, color: item.color),
              ),
            ),
          ),
          Text(
            _headline(item),
            maxLines: item.event == null ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: _serif(narrow || item.event == null ? 13 : 16),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  item.when,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(10, color: _nightSoft),
                ),
              ),
              // A narrow card has room for the date, not the status too.
              if (!narrow)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5CF8B),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    item.status,
                    style: _sans(
                      9,
                      color: const Color(0xFF201607),
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// The thin lit line the topic circles sit on.
class _ArcPainter extends CustomPainter {
  final Color color;

  const _ArcPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(-14, 62)
      ..quadraticBezierTo(size.width / 2, -12, size.width + 14, 62);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.color != color;
}

/// The session's start, length and end.
class _Timeline extends StatelessWidget {
  final DateTime? start, end;
  final String expected;
  final int? developments;

  const _Timeline({
    this.start,
    this.end,
    required this.expected,
    this.developments,
  });

  static String _date(DateTime? day) =>
      day == null ? 'TBA' : DateFormat('MMM d').format(day);

  Widget _label(String a, String b, CrossAxisAlignment align, Color color) =>
      Column(
        crossAxisAlignment: align,
        children: [
          Text(a, style: _sans(11, color: color)),
          Text(b, style: _sans(11, color: color)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Column(
      children: [
        SizedBox(
          height: 16,
          width: double.infinity,
          child: CustomPaint(painter: _TrackPainter(c.accent, c.inkFaint)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _label(
              start == null ? 'Expected' : 'Starts',
              start == null ? expected : _date(start),
              CrossAxisAlignment.start,
              c.accent,
            ),
            _label(
              developments == null ? 'Sittings' : 'Updates',
              '${developments ?? 7}',
              CrossAxisAlignment.center,
              c.inkSoft,
            ),
            _label('Ends', _date(end), CrossAxisAlignment.end, c.inkSoft),
          ],
        ),
      ],
    );
  }
}

class _TrackPainter extends CustomPainter {
  final Color accent, rest;

  const _TrackPainter(this.accent, this.rest);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Paint()
      ..strokeWidth = 2.5
      ..color = rest.withValues(alpha: 0.5);
    canvas.drawLine(Offset(7, y), Offset(size.width - 7, y), line);
    canvas.drawCircle(Offset(7, y), 7, Paint()..color = accent);
    canvas.drawCircle(Offset(7, y), 3, Paint()..color = Colors.white);
    for (final x in [size.width / 2, size.width - 7]) {
      canvas.drawCircle(Offset(x, y), 6, Paint()..color = rest);
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.accent != accent || old.rest != rest;
}
