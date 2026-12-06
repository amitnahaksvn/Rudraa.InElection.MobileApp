import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/heartbeat.dart';
import 'pulse_data.dart';
import 'pulse_view.dart';

const _ground = Color(0xFF04151C);
const _panel = Color(0xFF0A232D);
const _cyan = Color(0xFF22DDEB);
const _soft = Color(0xFFB4BED3);
const _line = Color(0x3322DDEB);

TextStyle _type(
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

/// The Pulse tab, with two views to switch between: The Pulse and What's
/// Happening. Both are placeholder data (pulse_data.dart) until the server has
/// them. Always dark, as the night-sky artwork is.
class PulsePage extends StatefulWidget {
  const PulsePage({super.key});

  @override
  State<PulsePage> createState() => _PulsePageState();
}

class _PulsePageState extends State<PulsePage> {
  int _view = 0;
  int _filter = 0;
  int _slide = 0;
  final Set<String> _saved = {};

  void _soon() => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('Coming soon')));

  @override
  Widget build(BuildContext context) {
    final filter = spotlightFilters[_filter].$2;
    final events = [
      for (final e in upcomingEvents)
        if (filter == 'All' || filter == 'Upcoming' || e.tags.contains(filter))
          e,
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _ground,
        body: Stack(
          children: [
            const Positioned.fill(child: _Backdrop()),
            if (_view == 0) ...[
              Positioned(
                top: MediaQuery.viewPaddingOf(context).top + 40,
                left: 0,
                right: 0,
                child: const _Hero(),
              ),
              Column(
                children: [
                  _header(context),
                  Expanded(child: PulseView(onSoon: _soon)),
                ],
              ),
            ] else
              ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _header(context),
                  _filters(),
                  const SizedBox(height: 16),
                  _slides(),
                  _heading(
                    Icons.calendar_month_outlined,
                    'Upcoming Events',
                    trailing: TextButton(
                      onPressed: _soon,
                      child: Text(
                        'View All →',
                        style: _type(13, color: _cyan, weight: FontWeight.w700),
                      ),
                    ),
                  ),
                  _upcoming(events),
                  _heading(Icons.language, 'Explore the World of Events'),
                  _categories(),
                  const SizedBox(height: 14),
                  _follow(),
                ],
              ),
            // What scrolls up stays out from under the clock.
            if (_view == 1)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: MediaQuery.viewPaddingOf(context).top,
                child: const ColoredBox(color: Color(0xD904151C)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Stack(
    children: [
      if (_view == 1)
        Positioned(
          top: 0,
          right: 0,
          width: 250,
          child: ShaderMask(
            // Melts into the page on its left and lower edges.
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const RadialGradient(
              center: Alignment(0.6, -0.4),
              radius: 0.85,
              colors: [Colors.white, Colors.white, Colors.transparent],
              stops: [0, 0.6, 1],
            ).createShader(r),
            child: Image.asset(
              'assets/spotlight/header.jpg',
              fit: BoxFit.cover,
            ),
          ),
        ),
      Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          MediaQuery.viewPaddingOf(context).top + 8,
          10,
          18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _switch(),
            if (_view == 1) ...[
              const SizedBox(height: 18),
              Text.rich(
                TextSpan(
                  text: 'What’s\nHappening',
                  children: const [
                    TextSpan(
                      text: '.',
                      style: TextStyle(color: _cyan),
                    ),
                  ],
                ),
                style: _type(36, weight: FontWeight.w800, height: 1.05),
              ),
              const SizedBox(height: 10),
              Text(
                'The moments, events and\nstories shaping our world.',
                style: _type(13.5, color: _soft),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  /// Moves between the page's two views.
  Widget _switch() => Container(
    margin: const EdgeInsets.only(right: 8),
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: _line),
    ),
    child: Row(
      children: [
        for (final (i, label) in const [
          'The Pulse',
          'What’s Happening',
        ].indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: _view == i,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: _view == i ? const Color(0xFF0B3844) : null,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: _view == i ? _cyan : Colors.transparent,
                      width: 1.4,
                    ),
                  ),
                  shadows: [
                    if (_view == i)
                      BoxShadow(
                        color: _cyan.withValues(alpha: 0.45),
                        blurRadius: 12,
                      ),
                  ],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => setState(() => _view = i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (i == 0) ...[
                            Heartbeat(size: 18, color: _cyan),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: _type(
                                13,
                                color: Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _filters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Row(
      spacing: 8,
      children: [
        for (final (i, (icon, label)) in spotlightFilters.indexed)
          Material(
            color: i == _filter ? _cyan : _panel,
            shape: StadiumBorder(
              side: BorderSide(color: i == _filter ? _cyan : _line),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => setState(() => _filter = i),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: i == _filter ? _ground : Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: _type(
                        13,
                        color: i == _filter ? _ground : Colors.white,
                        weight: FontWeight.w600,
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

  Widget _slides() => SizedBox(
    height: 220 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6),
    child: PageView.builder(
      itemCount: spotlightSlides.length,
      onPageChanged: (i) => setState(() => _slide = i),
      itemBuilder: (_, i) => _SlideCard(
        slide: spotlightSlides[i],
        index: i,
        current: _slide,
        count: spotlightSlides.length,
        onExplore: _soon,
      ),
    ),
  );

  Widget _heading(IconData icon, String title, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 18, 8, 10),
    child: Row(
      children: [
        Icon(icon, color: _cyan, size: 21),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title, style: _type(17, weight: FontWeight.w700)),
        ),
        ?trailing,
      ],
    ),
  );

  Widget _upcoming(List<SpotlightEvent> events) {
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Text('Nothing here yet.', style: _type(13, color: _soft)),
      );
    }
    return SizedBox(
      height: 140 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: events.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final e = events[i];
          final saved = _saved.contains(e.title);
          return _Art(
            width: 148,
            asset: e.image,
            onTap: _soon,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Pill(label: e.dateLabel, color: const Color(0xFF12B53F)),
                  const SizedBox(height: 6),
                  Text(
                    e.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _type(13.5, weight: FontWeight.w700),
                  ),
                  Row(
                    children: [
                      Icon(
                        e.place == 'India'
                            ? Icons.location_on_outlined
                            : Icons.language,
                        size: 12,
                        color: _soft,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(e.place, style: _type(11, color: _soft)),
                      ),
                      InkResponse(
                        onTap: () => setState(
                          () => saved
                              ? _saved.remove(e.title)
                              : _saved.add(e.title),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            saved ? Icons.bookmark : Icons.bookmark_border,
                            size: 19,
                            color: Colors.white,
                            semanticLabel: saved ? 'Unsave' : 'Save',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _categories() => Stack(
    children: [
      Positioned(
        right: 0,
        top: 0,
        bottom: 0,
        width: 190,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            colors: [Colors.transparent, Colors.white],
            stops: [0, 0.45],
          ).createShader(r),
          child: Image.asset('assets/spotlight/globe.jpg', fit: BoxFit.cover),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: FractionallySizedBox(
          widthFactor: 0.62,
          alignment: Alignment.centerLeft,
          child: Column(
            spacing: 8,
            children: [
              for (final c in spotlightCategories)
                Material(
                  borderRadius: BorderRadius.circular(12),
                  color: Color.alphaBlend(
                    c.color.withValues(alpha: 0.28),
                    _ground,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _soon,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: c.color.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(c.icon, color: c.color, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.title,
                                  style: _type(12, weight: FontWeight.w700),
                                ),
                                Text(
                                  c.subtitle,
                                  style: _type(10, color: _soft),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward,
                            size: 16,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _follow() => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
      gradient: const LinearGradient(
        colors: [Color(0xFF0B3844), Color(0xFF3A2352)],
      ),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, color: Color(0xFFFFC83D), size: 30),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Never miss a moment.',
                    style: _type(13.5, weight: FontWeight.w700),
                  ),
                  Text(
                    'Follow your favourite events and get updates.',
                    style: _type(11, color: _soft),
                  ),
                ],
              ),
            ),
          ],
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          style: FilledButton.styleFrom(
            backgroundColor: _cyan,
            foregroundColor: _ground,
          ),
          child: Text(
            'Explore Your Feed →',
            style: _type(12.5, color: _ground, weight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// Deep teal, lit from the top right.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(0.7, -0.75),
        radius: 1.3,
        colors: [Color(0xFF0C3A4C), Color(0xFF062029), _ground],
        stops: [0, 0.45, 1],
      ),
    ),
  );
}

/// The globe and Parliament, melting into the page on the left and below.
class _Hero extends StatelessWidget {
  const _Hero();

  Widget _fade(
    AlignmentGeometry from,
    AlignmentGeometry to,
    double solid,
    Widget child,
  ) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (r) => LinearGradient(
      begin: from,
      end: to,
      colors: const [Colors.transparent, Colors.white],
      stops: [0.04, solid],
    ).createShader(r),
    child: child,
  );

  @override
  Widget build(BuildContext context) => Center(
    // The masks leave the last row as a faint line, so it is cut off.
    child: ClipRect(
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 0.985,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: AspectRatio(
            aspectRatio: 519 / 212,
            child: _fade(
              Alignment.centerLeft,
              Alignment.centerRight,
              0.35,
              _fade(
                Alignment.bottomCenter,
                Alignment.topCenter,
                0.4,
                _fade(
                  Alignment.topCenter,
                  Alignment.bottomCenter,
                  0.18,
                  Image.asset('assets/pulse/hero.jpg', fit: BoxFit.cover),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A rounded card of artwork, darkened at the foot for the words on it.
class _Art extends StatelessWidget {
  final String? asset;
  final List<Color> fallback;
  final double? width;
  final VoidCallback onTap;
  final Widget child;

  const _Art({
    required this.asset,
    required this.onTap,
    required this.child,
    this.fallback = const [Color(0xFF10404C), Color(0xFF0A232D)],
    this.width,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    clipBehavior: Clip.antiAlias,
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _line),
    ),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: LinearGradient(colors: fallback),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (asset != null) Image.asset(asset!, fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xE604151C)],
              stops: [0.35, 1],
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, child: child),
        ),
      ],
    ),
  );
}

class _SlideCard extends StatelessWidget {
  final SpotlightSlide slide;
  final int index;
  final int current;
  final int count;
  final VoidCallback onExplore;

  const _SlideCard({
    required this.slide,
    required this.index,
    required this.current,
    required this.count,
    required this.onExplore,
  });

  @override
  Widget build(BuildContext context) {
    final days = slide.date.difference(DateUtils.dateOnly(DateTime.now()));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: _Art(
        asset: slide.image,
        fallback: slide.colors,
        onTap: onExplore,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (days.inDays > 0)
                      _Pill(
                        label: 'In ${days.inDays} days',
                        color: const Color(0xFF5B2FC2),
                        icon: Icons.schedule,
                      ),
                    const SizedBox(height: 8),
                    Text(
                      slide.kicker,
                      style: _type(22, weight: FontWeight.w800),
                    ),
                    Text(
                      slide.title,
                      style: _type(
                        36,
                        color: _cyan,
                        weight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    Text(slide.text, style: _type(12.5)),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: onExplore,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _cyan),
                      ),
                      child: Text(
                        '${slide.action} →',
                        style: _type(12.5, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  for (var i = 0; i < count; i++)
                    Container(
                      width: i == current ? 14 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == current ? _cyan : Colors.white38,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              right: 14,
              bottom: 10,
              child: Text(
                '${index + 1} / $count',
                style: _type(12, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const _Pill({required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
        ],
        Text(label, style: _type(11, weight: FontWeight.w700)),
      ],
    ),
  );
}
