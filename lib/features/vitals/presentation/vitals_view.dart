import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/theme/app_typography.dart';
import '../data/vitals_location.dart';
import '../data/vitals_repository.dart';

/// The Vitals tab: the day's numbers and the week ahead at a glance.
///
/// The weather, air quality and rates are read from outside and refreshed
/// hourly (see [VitalsRepository]). Weekly Watch and Upcoming This Week are
/// still written into the app.
class VitalsView extends StatefulWidget {
  /// The room the header over the page takes.
  final double topInset;

  const VitalsView({super.key, required this.topInset});

  @override
  State<VitalsView> createState() => _VitalsViewState();
}

class _VitalsViewState extends State<VitalsView> with WidgetsBindingObserver {
  Vitals _vitals = const Vitals();
  bool _loading = false;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
    // Moves the "updated" time on, and reads again once an hour has passed.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!VitalsRepository.isFresh(_vitals)) _refresh();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the phone's settings, location may have been turned on.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!VitalsRepository.isFresh(_vitals) ||
        _vitals.place != PlaceStatus.found) {
      _refresh();
    }
  }

  Future<void> _start() async {
    final cached = await VitalsRepository.cached();
    if (!mounted) return;
    if (cached != null) setState(() => _vitals = cached);
    if (!VitalsRepository.isFresh(cached) ||
        cached?.place != PlaceStatus.found) {
      await _refresh();
    }
  }

  Future<void> _refresh({bool askLocation = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final vitals = await VitalsRepository.refresh(askLocation: askLocation);
      if (mounted) setState(() => _vitals = vitals);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _allowLocation() async {
    final status = _vitals.place;
    if (status == PlaceStatus.deniedForever || status == PlaceStatus.off) {
      await VitalsPlace.openSettings(status);
    } else {
      await _refresh(askLocation: true);
    }
  }

  String get _updated {
    if (_loading) return 'Updating…';
    final at = _vitals.at;
    if (at == null) return 'Not updated';
    final minutes = VitalsRepository.now().difference(at).inMinutes;
    if (minutes < 1) return 'Updated just now';
    if (minutes < 60) return 'Updated $minutes min ago';
    return 'Updated ${minutes ~/ 60} h ago';
  }

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    return ListView(
      key: const ValueKey('vitals'),
      padding: EdgeInsets.fromLTRB(12, widget.topInset, 12, 28),
      children: [
        _Heading(p, _updated),
        const SizedBox(height: 8),
        _Weather(_vitals, onAllow: _allowLocation),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _Markets(p, _vitals)),
              const SizedBox(width: 8),
              Expanded(child: _Metals(p, _vitals)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const _WeeklyWatch(),
        const SizedBox(height: 6),
        _QuickPulse(p, _vitals),
        const SizedBox(height: 8),
        _Upcoming(p),
      ],
    );
  }
}

/// A rupee or plain figure in Indian grouping.
String _number(double value, [int decimals = 0]) =>
    NumberFormat.decimalPatternDigits(
      locale: 'en_IN',
      decimalDigits: decimals,
    ).format(value);

String _rupees(Reading? r, [int decimals = 0]) =>
    r == null ? '—' : '₹${_number(r.value, decimals)}';

String _dollars(Reading? r, [int decimals = 0]) => r == null
    ? '—'
    : '\$${NumberFormat.decimalPatternDigits(locale: 'en_US', decimalDigits: decimals).format(r.value)}';

/// "▲ +0.68%", or nothing where the move is not known.
String _move(Reading? r) {
  final change = r?.change;
  if (change == null) return '';
  // Unchanged is neither up nor down.
  if (change.abs() < 0.005) return '0.00%';
  final up = change >= 0;
  return '${up ? '▲' : '▼'} ${up ? '+' : ''}${change.toStringAsFixed(2)}%';
}

/// The colours of the cards that follow the theme. The picture cards are dark
/// in both.
class _Palette {
  final bool dark;
  const _Palette(this.dark);

  factory _Palette.of(BuildContext context) =>
      _Palette(Theme.of(context).brightness == Brightness.dark);

  Color get card => dark ? const Color(0xFF062434) : Colors.white;
  Color get edge => dark ? const Color(0xFF15506A) : const Color(0xFFD7E4EC);
  Color get ink => dark ? Colors.white : const Color(0xFF0B2233);
  Color get soft => dark ? const Color(0xFFA7BDCA) : const Color(0xFF55707F);
  Color get cyan => dark ? const Color(0xFF22E3EE) : const Color(0xFF07759A);
  Color get up => dark ? const Color(0xFF35E06C) : const Color(0xFF13863B);
  Color get down => dark ? const Color(0xFFFF5262) : const Color(0xFFC92A39);
  Color get gold => dark ? const Color(0xFFFFC53D) : const Color(0xFF9A6A00);
}

TextStyle _text(Color color, double size, [FontWeight? weight]) =>
    AppTypography.body(
      color,
      size: size,
    ).copyWith(fontWeight: weight ?? FontWeight.w400, height: 1.25);

/// One line, made smaller where the card is too narrow for it.
class _OneLine extends StatelessWidget {
  final String text;
  final TextStyle style;
  const _OneLine(this.text, this.style);

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, style: style, maxLines: 1),
  );
}

class _Heading extends StatelessWidget {
  final _Palette p;
  final String updated;
  const _Heading(this.p, this.updated);

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      // The tab above already names the page.
      Expanded(
        child: Text('Key updates at a glance', style: _text(p.soft, 12)),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: p.card.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: p.edge),
        ),
        child: Row(
          children: [
            Icon(Icons.access_time_rounded, size: 14, color: p.ink),
            const SizedBox(width: 6),
            Text(updated, style: _text(p.ink, 11.5)),
          ],
        ),
      ),
    ],
  );
}

/// The sky the weather card draws: its ground, its words and its icons follow
/// the weather; the air quality side follows the AQI.
class _Weather extends StatelessWidget {
  final Vitals vitals;
  final VoidCallback onAllow;
  const _Weather(this.vitals, {required this.onAllow});

  @override
  Widget build(BuildContext context) {
    const soft = Color(0xFFD6E6EF);
    final located = vitals.place == PlaceStatus.found;
    final temperature = vitals.temperature;
    final air = _AirLevel.of(vitals.aqi);
    final look = _Look.of(vitals.sky, vitals.night, temperature);
    final card = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: CustomPaint(
        painter: _SkyPainter(look, air.leaves),
        foregroundPainter: const _EdgePainter(Color(0x8834C3E0)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Row(
            children: [
              SizedBox(width: 66, height: 56, child: look.icon()),
              const SizedBox(width: 12),
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: _OneLine(
                            vitals.city ??
                                (located ? 'Your location' : 'Location'),
                            _text(Colors.white, 13.5, FontWeight.w600),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_drop_down_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
                    Text(
                      temperature == null ? '--°C' : '${temperature.round()}°C',
                      style: _text(Colors.white, 24, FontWeight.w800),
                    ),
                    _OneLine(
                      !located && temperature == null
                          ? 'Tap to allow location'
                          : look.label,
                      _text(soft, 12.5),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 56, color: const Color(0x55FFFFFF)),
              const SizedBox(width: 18),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.eco_rounded, size: 17, color: air.light),
                        const SizedBox(width: 6),
                        Text(
                          'AQI',
                          style: _text(Colors.white, 13, FontWeight.w700),
                        ),
                      ],
                    ),
                    Text(
                      '${vitals.aqi ?? '--'}',
                      style: _text(Colors.white, 24, FontWeight.w800),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: air.colour,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: _OneLine(
                        air.label,
                        _text(Colors.white, 12, FontWeight.w700),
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
    if (located || temperature != null) return card;
    return Semantics(
      button: true,
      child: GestureDetector(onTap: onAllow, child: card),
    );
  }
}

/// How the weather card looks under one kind of sky.
class _Look {
  final String label;
  final List<Color> ground;
  final IconData? front;
  final Color frontColour;

  /// What peeks out behind [front]: the sun or the moon.
  final IconData? back;
  final Color backColour;

  const _Look(
    this.label,
    this.ground, {
    this.front = Icons.cloud_rounded,
    this.frontColour = const Color(0xFFEFF4F8),
    this.back,
    this.backColour = const Color(0xFFFFC21E),
  });

  static const _moon = Color(0xFFF4E7B0);

  factory _Look.of(Sky? sky, bool night, double? temperature) {
    final orb = night ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded;
    final orbColour = night ? _moon : const Color(0xFFFFC21E);
    const day = [Color(0xFF0B3454), Color(0xFF0F4F78), Color(0xFF2D7398)];
    const dark = [Color(0xFF0D1B36), Color(0xFF1E3050), Color(0xFF35486A)];
    return switch (sky) {
      Sky.clear => _Look(
        'Clear',
        night
            ? const [Color(0xFF0A1033), Color(0xFF1B2456), Color(0xFF34386E)]
            : (temperature ?? 0) >= 35
            ? const [Color(0xFF8F3D12), Color(0xFFC4651A), Color(0xFFE39235)]
            : const [Color(0xFF12558F), Color(0xFF2479B8), Color(0xFF52A4D8)],
        front: orb,
        frontColour: orbColour,
      ),
      Sky.cloudy => const _Look('Cloudy', [
        Color(0xFF354450),
        Color(0xFF4D5F6D),
        Color(0xFF6F808E),
      ]),
      Sky.fog => const _Look('Fog', [
        Color(0xFF46535C),
        Color(0xFF64717A),
        Color(0xFF86929A),
      ], front: Icons.foggy),
      Sky.rain => const _Look(
        'Rain',
        [Color(0xFF14253A), Color(0xFF213D56), Color(0xFF365873)],
        back: Icons.water_drop_rounded,
        backColour: Color(0xFF6EC2FF),
      ),
      Sky.storm => const _Look(
        'Thunderstorm',
        [Color(0xFF171328), Color(0xFF2E2850), Color(0xFF4B4175)],
        back: Icons.bolt_rounded,
        backColour: Color(0xFFFFD23F),
      ),
      Sky.snow => const _Look('Snow', [
        Color(0xFF33546F),
        Color(0xFF52769A),
        Color(0xFF7FA0BB),
      ], front: Icons.ac_unit_rounded),
      // Partly cloudy, which is also what stands while nothing is known.
      Sky.partly || null => _Look(
        sky == null ? '' : 'Partly Cloudy',
        night ? dark : day,
        back: orb,
        backColour: orbColour,
      ),
    };
  }

  Widget icon() => Stack(
    children: [
      if (back != null)
        Positioned(
          left: 0,
          top: 0,
          child: Icon(back, size: 44, color: backColour),
        ),
      Positioned(
        right: 0,
        bottom: -4,
        child: Icon(front, size: 50, color: frontColour),
      ),
    ],
  );
}

/// The US AQI's bands, each with its name and colours.
class _AirLevel {
  final String label;

  /// The pill, the leaf icon, and the foliage on the card's right.
  final Color colour, light, leaves;

  const _AirLevel(this.label, this.colour, this.light, this.leaves);

  factory _AirLevel.of(int? aqi) => switch (aqi) {
    null => const _AirLevel(
      '--',
      Color(0xFF5D7685),
      Color(0xFFA7BDCA),
      Color(0xFF3F6072),
    ),
    <= 50 => const _AirLevel(
      'Good',
      Color(0xFF16A53A),
      Color(0xFF3BDB5E),
      Color(0xFF2F7D32),
    ),
    <= 100 => const _AirLevel(
      'Moderate',
      Color(0xFFB07D00),
      Color(0xFFFFD23F),
      Color(0xFF8C7A1E),
    ),
    <= 150 => const _AirLevel(
      'Sensitive',
      Color(0xFFD96A12),
      Color(0xFFFF9B42),
      Color(0xFF9A531C),
    ),
    <= 200 => const _AirLevel(
      'Unhealthy',
      Color(0xFFD03434),
      Color(0xFFFF6B6B),
      Color(0xFF8E2F2F),
    ),
    <= 300 => const _AirLevel(
      'Very poor',
      Color(0xFF8E44AD),
      Color(0xFFC98BE3),
      Color(0xFF5E3178),
    ),
    _ => const _AirLevel(
      'Hazardous',
      Color(0xFF7E1F2E),
      Color(0xFFE0667A),
      Color(0xFF5A1622),
    ),
  };
}

/// The weather card's ground: a sky with clouds, and leaves on the right.
class _SkyPainter extends CustomPainter {
  final _Look look;
  final Color leaves;
  const _SkyPainter(this.look, this.leaves);

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: look.ground,
        ).createShader(all),
    );
    final cloud = Paint()
      ..color = const Color(0x40FFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
    for (final (x, y, r) in const [
      (0.02, 1.0, 26.0),
      (0.12, 1.05, 34.0),
      (0.40, 1.08, 26.0),
      (0.50, 1.02, 18.0),
      (0.82, 0.18, 24.0),
    ]) {
      canvas.drawCircle(Offset(size.width * x, size.height * y), r, cloud);
    }
    // Darker and lighter leaves of the one colour.
    for (final (x, y, r, shade) in const [
      (1.00, 0.20, 30.0, 0.0),
      (0.93, 0.55, 26.0, -0.2),
      (1.00, 0.85, 40.0, -0.35),
      (0.86, 0.95, 30.0, 0.15),
      (0.76, 1.08, 26.0, -0.1),
      (0.97, 0.42, 16.0, 0.3),
      (0.88, 0.80, 15.0, 0.4),
    ]) {
      canvas.drawCircle(
        Offset(size.width * x, size.height * y),
        r,
        Paint()
          ..color = Color.lerp(
            leaves,
            shade < 0 ? Colors.black : Colors.white,
            shade.abs() * 0.8,
          )!
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.leaves != leaves || old.look.ground != look.ground;
}

class _EdgePainter extends CustomPainter {
  final Color color;
  const _EdgePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      const Radius.circular(16),
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..color = color,
  );

  @override
  bool shouldRepaint(_EdgePainter old) => old.color != color;
}

class _Box extends StatelessWidget {
  final _Palette p;
  final Widget child;
  final Color? edge;
  final EdgeInsetsGeometry padding;
  const _Box(
    this.p, {
    required this.child,
    this.edge,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: p.card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: edge ?? p.edge),
    ),
    child: child,
  );
}

/// The head of the two half-width cards.
class _CardHead extends StatelessWidget {
  final _Palette p;
  final Widget icon;
  final String title;
  final Color tint;
  const _CardHead(this.p, this.icon, this.title, this.tint);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 7, 4, 7),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [tint.withValues(alpha: 0.05), tint.withValues(alpha: 0.28)],
      ),
      border: Border(bottom: BorderSide(color: p.edge)),
    ),
    child: Row(
      children: [
        icon,
        const SizedBox(width: 6),
        Expanded(child: _OneLine(title, _text(p.ink, 13.5, FontWeight.w700))),
      ],
    ),
  );
}

class _Markets extends StatelessWidget {
  final _Palette p;
  final Vitals vitals;
  const _Markets(this.p, this.vitals);

  Widget _index(String name, Reading? r) {
    final color = (r?.change ?? 0) < 0 ? p.down : p.up;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OneLine(name, _text(p.soft, 11.5)),
            _OneLine(
              r == null ? '—' : _number(r.value),
              _text(p.ink, 17, FontWeight.w800),
            ),
            _OneLine(_move(r), _text(color, 11.5, FontWeight.w700)),
            const SizedBox(height: 4),
            SizedBox(
              height: 20,
              width: double.infinity,
              child: CustomPaint(
                painter: _SparkPainter(r?.line ?? const [], color),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _Box(
    p,
    edge: p.cyan.withValues(alpha: 0.45),
    child: Column(
      children: [
        _CardHead(
          p,
          Icon(Icons.trending_up_rounded, size: 20, color: p.up),
          'Markets',
          p.cyan,
        ),
        const SizedBox(height: 6),
        IntrinsicHeight(
          child: Row(
            children: [
              _index('Sensex', vitals.readings['sensex']),
              VerticalDivider(width: 1, color: p.edge),
              _index('Nifty', vitals.readings['nifty']),
            ],
          ),
        ),
        const SizedBox(height: 6),
      ],
    ),
  );
}

/// The day's line, filled under.
class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  const _SparkPainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final low = values.reduce(math.min), high = values.reduce(math.max);
    final span = high == low ? 1.0 : high - low;
    final line = Path();
    for (var i = 0; i < values.length; i++) {
      final at = Offset(
        size.width * i / (values.length - 1),
        size.height * (0.96 - 0.86 * (values[i] - low) / span),
      );
      i == 0 ? line.moveTo(at.dx, at.dy) : line.lineTo(at.dx, at.dy);
    }
    final under = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      under,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.color != color || old.values != values;
}

/// Three gold bars, stacked.
class _BarsPainter extends CustomPainter {
  final Color color;
  const _BarsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    void bar(double left, double top) {
      final w = size.width * 0.46, h = size.height * 0.36;
      canvas.drawPath(
        Path()
          ..moveTo(left + w * 0.22, top)
          ..lineTo(left + w * 0.78, top)
          ..lineTo(left + w, top + h)
          ..lineTo(left, top + h)
          ..close(),
        paint,
      );
    }

    bar(size.width * 0.27, size.height * 0.12);
    bar(0, size.height * 0.55);
    bar(size.width * 0.54, size.height * 0.55);
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.color != color;
}

class _Metals extends StatelessWidget {
  final _Palette p;
  final Vitals vitals;
  const _Metals(this.p, this.vitals);

  Widget _row(String name, Reading? r) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      spacing: 4,
      children: [
        Expanded(flex: 10, child: _OneLine(name, _text(p.soft, 10.5))),
        Expanded(
          flex: 7,
          child: _OneLine(_rupees(r), _text(p.ink, 12, FontWeight.w700)),
        ),
        Expanded(
          flex: 6,
          child: _OneLine(
            _move(r),
            _text((r?.change ?? 0) < 0 ? p.down : p.up, 10.5, FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => _Box(
    p,
    edge: p.gold.withValues(alpha: 0.45),
    child: Column(
      children: [
        _CardHead(
          p,
          SizedBox(
            width: 22,
            height: 18,
            child: CustomPaint(painter: _BarsPainter(p.gold)),
          ),
          'Precious Metals',
          p.gold,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _row('Gold (24K, 10 g)', vitals.readings['gold24']),
                Divider(height: 1, color: p.edge),
                _row('Gold (22K, 10 g)', vitals.readings['gold22']),
                Divider(height: 1, color: p.edge),
                _row('Silver (1 kg)', vitals.readings['silver']),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _WeeklyWatch extends StatelessWidget {
  const _WeeklyWatch();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      height: 94,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/pulse/parliament.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF1B1740),
                  Color(0xCC231B45),
                  Color(0x22000000),
                ],
                stops: [0, 0.45, 1],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_rounded,
                      size: 18,
                      color: Color(0xFFFF6B7A),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Weekly Watch',
                      style: _text(
                        const Color(0xFFFFC53D),
                        14,
                        FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Key things to watch\nthis week',
                  style: _text(Colors.white, 16.5, FontWeight.w800),
                ),
              ],
            ),
          ),
          const CustomPaint(painter: _EdgePainter(Color(0x66B7A4FF))),
        ],
      ),
    ),
  );
}

class _QuickPulse extends StatelessWidget {
  final _Palette p;
  final Vitals vitals;
  const _QuickPulse(this.p, this.vitals);

  Widget _tile(Widget icon, String name, String value, Color tint) => Expanded(
    child: Container(
      padding: const EdgeInsets.fromLTRB(5, 6, 5, 6),
      decoration: BoxDecoration(
        color: Color.alphaBlend(tint.withValues(alpha: 0.18), p.card),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: [
          SizedBox(height: 26, child: Center(child: icon)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name, style: _text(p.soft, 11.5)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: _text(p.ink, 13, FontWeight.w800)),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Icon(Icons.bolt_rounded, size: 26, color: p.cyan),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Quick Pulse', style: _text(p.ink, 16, FontWeight.w800)),
              Text('Other key trackers', style: _text(p.soft, 11)),
            ],
          ),
        ],
      ),
      const SizedBox(height: 4),
      Row(
        spacing: 8,
        children: [
          _tile(
            const Icon(
              Icons.local_gas_station_rounded,
              size: 26,
              color: Color(0xFFFF6B6B),
            ),
            'Fuel',
            vitals.readings['petrol'] == null
                ? '—'
                : '${_rupees(vitals.readings['petrol'], 2)}/L',
            const Color(0xFFE5484D),
          ),
          _tile(
            const CircleAvatar(
              radius: 13,
              backgroundColor: Color(0xFF5B5BE6),
              child: Icon(
                Icons.currency_rupee_rounded,
                size: 17,
                color: Colors.white,
              ),
            ),
            'USD / INR',
            _rupees(vitals.readings['usdInr'], 2),
            const Color(0xFF5B5BE6),
          ),
          _tile(
            const Icon(
              Icons.oil_barrel_rounded,
              size: 26,
              color: Color(0xFF2F9BFF),
            ),
            'Crude Oil',
            vitals.readings['crude'] == null
                ? '—'
                : '${_dollars(vitals.readings['crude'], 2)}/bbl',
            const Color(0xFF1D8FE0),
          ),
          _tile(
            const Icon(
              Icons.currency_bitcoin_rounded,
              size: 28,
              color: Color(0xFFF7A11B),
            ),
            'Bitcoin',
            _dollars(vitals.readings['bitcoin']),
            const Color(0xFFB9791C),
          ),
        ],
      ),
    ],
  );
}

class _Upcoming extends StatelessWidget {
  final _Palette p;
  const _Upcoming(this.p);

  Widget _row(String day, String title, String about, Color tint) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      children: [
        Container(
          width: 44,
          padding: const EdgeInsets.symmetric(vertical: 1),
          decoration: BoxDecoration(
            color: Color.alphaBlend(tint.withValues(alpha: 0.25), p.card),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tint.withValues(alpha: 0.6)),
          ),
          child: Column(
            children: [
              Text('Dec', style: _text(p.ink, 10, FontWeight.w600)),
              Text(day, style: _text(p.ink, 14, FontWeight.w800)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Transform.rotate(
          angle: 0.785,
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              border: Border.all(color: tint, width: 1.5),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _OneLine(title, _text(p.ink, 13, FontWeight.w600)),
              _OneLine(about, _text(p.soft, 11.5)),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => _Box(
    p,
    edge: p.cyan.withValues(alpha: 0.4),
    padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
    child: Column(
      children: [
        Row(
          children: [
            Icon(Icons.calendar_month_rounded, size: 19, color: p.cyan),
            const SizedBox(width: 8),
            Expanded(
              child: _OneLine(
                'Upcoming This Week',
                _text(p.ink, 15.5, FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        _row(
          '16',
          'Parliament Winter Session – Day 4',
          'Lok Sabha · Rajya Sabha',
          const Color(0xFF1FB8A6),
        ),
        _row(
          '17',
          'UP Assembly Elections – Key Updates',
          'Campaigns · Alliances · Announcements',
          const Color(0xFFD9538F),
        ),
        _row(
          '18',
          'G20 Declaration – Follow-up Meetings',
          'India · US · Trade · Global Economy',
          const Color(0xFF2F9BFF),
        ),
      ],
    ),
  );
}
