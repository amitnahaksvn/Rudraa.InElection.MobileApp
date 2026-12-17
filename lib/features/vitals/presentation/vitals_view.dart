import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/names.dart';
import '../../../core/theme/app_typography.dart';
import '../../pulse/data/pulse_event.dart';
import '../../pulse/presentation/pulse_event_pages.dart';
import '../../pulse/presentation/pulse_photo.dart';
import '../data/vitals_location.dart';
import '../data/vitals_repository.dart';

/// The Vitals tab: the day's numbers and the Pulse events that matter.
///
/// The weather, air quality and rates are read from outside and refreshed
/// hourly (see [VitalsRepository]). Trending Pulse comes from the Pulse
/// events (see [PulseEvent]).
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

  /// Whether the phone's place has been looked at once, so the page does not
  /// flash "share your location" before it knows.
  bool _checked = false;
  Timer? _clock;
  Timer? _watch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    VitalsPlace.changes.addListener(_placeChanged);
    _start();
    // Moves the "updated" time on, and reads again once an hour has passed.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!VitalsRepository.isFresh(_vitals)) _refresh();
    });
    // While there is no location, notices it being turned on, wherever that
    // is done, and fills the page in without being asked.
    _watch = Timer.periodic(const Duration(seconds: 3), (_) => _watchPlace());
  }

  bool _watching = false;

  Future<void> _watchPlace() async {
    if (!mounted ||
        !_checked ||
        _loading ||
        _watching ||
        _vitals.place == PlaceStatus.found) {
      return;
    }
    _watching = true;
    try {
      final place = await VitalsRepository.locate(ask: false);
      if (mounted && place.status == PlaceStatus.found) await _refresh();
    } finally {
      _watching = false;
    }
  }

  @override
  void dispose() {
    VitalsPlace.changes.removeListener(_placeChanged);
    _clock?.cancel();
    _watch?.cancel();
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

  // The location was changed in Settings: nothing on show is for it.
  void _placeChanged() {
    if (!mounted) return;
    setState(() {
      _vitals = const Vitals();
      _checked = false;
    });
    _refresh();
  }

  Future<void> _start() async {
    final cached = await VitalsRepository.cached();
    if (!mounted) return;
    if (cached != null) {
      setState(() {
        _vitals = cached;
        _checked = cached.place == PlaceStatus.found;
      });
    }
    if (!VitalsRepository.isFresh(cached) ||
        cached?.place != PlaceStatus.found) {
      await _refresh();
    }
  }

  Future<void> _refresh({bool askLocation = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      // The page fills in as each part arrives, not once the slowest is in.
      final vitals = await VitalsRepository.refresh(
        askLocation: askLocation,
        // With no place the page only asks; the rates wait for one.
        ratesWithoutPlace: false,
        onUpdate: (vitals) {
          if (mounted) {
            setState(() {
              _vitals = vitals;
              _checked = true;
            });
          }
        },
      );
      if (mounted) setState(() => _vitals = vitals);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _checked = true;
        });
      }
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
    if (_loading) return tr('Updating…');
    final at = _vitals.at;
    if (at == null) return tr('Not updated');
    final minutes = VitalsRepository.now().difference(at).inMinutes;
    if (minutes < 1) return tr('Updated just now');
    if (minutes < 60) return trf('Updated {n} min ago', {'n': '$minutes'});
    return trf('Updated {n} h ago', {'n': '${minutes ~/ 60}'});
  }

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    // Everything here is for the reader's place: with none, only the ask.
    if (_vitals.place != PlaceStatus.found) {
      if (!_checked) {
        return ListView(
          key: const ValueKey('vitals-needs-location'),
          padding: EdgeInsets.fromLTRB(12, widget.topInset, 12, 28),
          children: const [
            SizedBox(height: 120),
            Center(child: CircularProgressIndicator.adaptive()),
          ],
        );
      }
      return LocationAsk(
        key: const ValueKey('vitals-needs-location'),
        topInset: widget.topInset,
        name: tr('Vitals'),
        about: tr(
          'Get real-time updates for your city —\nweather, air quality, fuel, gold, silver and more.',
        ),
        status: _vitals.place,
        busy: _loading,
        onAllow: _allowLocation,
        gets: _gets,
        privacy: tr(
          'We only use your approximate location (within ~1 km) to show relevant updates.',
        ),
      );
    }
    // One screen, never scrolled, and all of it used: on a phone taller than
    // the page, Trending Pulse grows to the bottom; on one too short for all
    // of it, the page is drawn a little smaller rather than cut off or
    // scrolled.
    const padding = 8.0;
    return LayoutBuilder(
      key: const ValueKey('vitals'),
      builder: (context, box) => Padding(
        padding: EdgeInsets.fromLTRB(12, widget.topInset, 12, padding),
        // Align, or a page shrunk to fit would sit against the left edge.
        child: Align(
          alignment: Alignment.topCenter,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: box.maxWidth - 24,
              child: _FillToBottom(
                // At least the screen's height; the page's own if that is more.
                minHeight: math.max(
                  0,
                  box.maxHeight - widget.topInset - padding,
                ),
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                      _QuickPulse(p, _vitals, _updated),
                      const SizedBox(height: 8),
                    ],
                  ),
                  _Upcoming(p),
                ],
              ),
            ),
          ),
        ),
      ),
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

/// What the Vitals ask promises.
const _gets = <LocationPerk>[
  LocationPerk(
    Icons.wb_cloudy_rounded,
    'Weather',
    'Temperature, rain\nand more',
    Color(0xFF3FA9F5),
    'assets/vitals/weather.png',
  ),
  LocationPerk(
    Icons.air_rounded,
    'Air Quality',
    'AQI and\nair health',
    Color(0xFF35E0A1),
    null,
  ),
  LocationPerk(
    Icons.local_gas_station_rounded,
    'Fuel Prices',
    'Petrol and diesel\nrates in your city',
    Color(0xFFFFA726),
    'assets/vitals/fuel.png',
  ),
  LocationPerk(
    Icons.workspace_premium_rounded,
    'Gold Price',
    '24K and 22K\n(per 10 g)',
    Color(0xFFFFC53D),
    'assets/vitals/gold.png',
  ),
  LocationPerk(
    Icons.diamond_rounded,
    'Silver Price',
    'Per kg\nrates',
    Color(0xFFB0BEC5),
    'assets/vitals/silver.png',
  ),
  LocationPerk(
    Icons.trending_up_rounded,
    'More Vitals',
    'Other city updates\nthat matter',
    Color(0xFF9B6BFF),
    'assets/vitals/trend.png',
  ),
];

/// What a page shows while it has no place for the reader: the ask, what it
/// gives, and a word on privacy. Built to fit one screen; a phone too short for
/// it scrolls rather than clips. Vitals and Around You both use it.
class LocationAsk extends StatelessWidget {
  final double topInset;

  /// The page's name, picked out in the title.
  final String name;
  final String about, privacy;
  final PlaceStatus status;

  /// Said under [about] in place of what [status] would say.
  final String? note;
  final bool busy;
  final VoidCallback onAllow;

  /// Another way in, under the button.
  final Widget? otherWay;
  final List<LocationPerk> gets;

  const LocationAsk({
    super.key,
    required this.topInset,
    required this.name,
    required this.about,
    required this.status,
    required this.busy,
    required this.onAllow,
    required this.gets,
    required this.privacy,
    this.note,
    this.otherWay,
  });

  String get _action => switch (status) {
    PlaceStatus.off => tr('Turn on location'),
    PlaceStatus.deniedForever => tr('Open settings'),
    _ => tr('Share My Location'),
  };

  String? get _hint =>
      note ??
      switch (status) {
        PlaceStatus.off => tr('Location is turned off on this phone.'),
        PlaceStatus.deniedForever => tr(
          'Location is blocked for this app. Allow it in Settings.',
        ),
        PlaceStatus.unknown => tr(
          'We couldn’t find your location yet. Try again.',
        ),
        _ => null,
      };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: IntrinsicHeight(child: _content(context, _Palette.of(context))),
      ),
    ),
  );

  Widget _content(BuildContext context, _Palette p) {
    const onButton = Color(0xFF06283A);
    final accent = p.dark ? p.cyan : const Color(0xFF0DB7DB);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The sky and skyline run edge to edge, up behind the tabs.
        CustomPaint(
          painter: _CityPainter(p.dark, ground: 42),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, topInset + 2, 20, 10),
            child: Column(
              children: [
                _Pin(p, accent),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: [
                      // The word order differs by language, so the sentence is
                      // one label with the highlighted word's place marked.
                      for (final (i, part) in tr(
                        'Make {vitals} Yours',
                      ).split('{vitals}').indexed) ...[
                        if (i > 0)
                          TextSpan(
                            text: name,
                            style: TextStyle(color: accent),
                          ),
                        TextSpan(text: part),
                      ],
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: _text(p.ink, 26, FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  about,
                  textAlign: TextAlign.center,
                  style: _text(p.ink.withValues(alpha: 0.86), 12.5),
                ),
                if (_hint case final hint?) ...[
                  const SizedBox(height: 4),
                  // On a backing: the line falls across the skyline.
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.card.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: _text(p.gold, 12, FontWeight.w600),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: busy ? null : onAllow,
                  child: Container(
                    width: 220,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF29E6F0), Color(0xFF14C3E6)],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF22E3EE).withValues(alpha: 0.4),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.navigation_rounded,
                          size: 18,
                          color: onButton,
                        ),
                        const SizedBox(width: 8),
                        // A longer word in another language shrinks to fit.
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                busy ? tr('Checking…') : _action,
                                style: _text(onButton, 15, FontWeight.w700),
                              ),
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
        // Under the skyline, on the plain page, where it reads.
        if (otherWay case final other?) Center(child: other),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(child: _Rule(p)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  tr('Here’s what you’ll get'),
                  style: _text(p.ink, 15, FontWeight.w700),
                ),
              ),
              Expanded(child: _Rule(p, flip: true)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            children: [
              for (var row = 0; row < 2; row++) ...[
                if (row > 0) const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = row * 3; i < row * 3 + 3; i++) ...[
                        if (i % 3 > 0) const SizedBox(width: 8),
                        Expanded(child: _GetTile(p, gets[i])),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: _Box(
            p,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            edge: p.cyan.withValues(alpha: 0.45),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.cyan.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock_rounded, size: 19, color: p.cyan),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Your privacy is safe'),
                        style: _text(p.ink, 14, FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(privacy, style: _text(p.soft, 11.5)),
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
}

/// The glowing pin over its ring.
class _Pin extends StatelessWidget {
  final _Palette p;
  final Color accent;
  const _Pin(this.p, this.accent);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 150,
    height: 100,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          bottom: 2,
          child: Container(
            width: 120,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accent.withValues(alpha: 0.55)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.35),
                  blurRadius: 12,
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 0,
          child: Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accent.withValues(alpha: 0.28),
                  accent.withValues(alpha: 0.06),
                ],
              ),
              border: Border.all(color: accent.withValues(alpha: 0.5)),
            ),
            child: Icon(Icons.location_on_rounded, size: 46, color: accent),
          ),
        ),
      ],
    ),
  );
}

class _Rule extends StatelessWidget {
  final _Palette p;
  final bool flip;
  const _Rule(this.p, {this.flip = false});

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: flip
            ? [p.cyan.withValues(alpha: 0.5), Colors.transparent]
            : [Colors.transparent, p.cyan.withValues(alpha: 0.5)],
      ),
    ),
  );
}

/// One of the things the reader gets: its icon, name and what it covers.
/// [title] and [body] are the English words, translated where they are drawn.
class LocationPerk {
  final IconData icon;
  final String title, body;
  final Color tint;

  /// Its picture, where there is one.
  final String? art;
  const LocationPerk(this.icon, this.title, this.body, this.tint, this.art);
}

/// One of the things the reader gets, tinted its own colour.
class _GetTile extends StatelessWidget {
  final _Palette p;
  final LocationPerk item;
  const _GetTile(this.p, this.item);

  @override
  Widget build(BuildContext context) {
    final tint = item.tint;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: 0.5)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              tint.withValues(alpha: p.dark ? 0.1 : 0.06),
              p.card,
            ),
            Color.alphaBlend(
              tint.withValues(alpha: p.dark ? 0.3 : 0.2),
              p.card,
            ),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            width: 78,
            height: 54,
            child: item.art == null || !p.dark
                ? Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, right: 6),
                      child: Icon(
                        item.icon,
                        size: 44,
                        color: tint.withValues(alpha: p.dark ? 0.22 : 0.4),
                      ),
                    ),
                  )
                : ShaderMask(
                    blendMode: BlendMode.dstIn,
                    // Fades in from the left, so the picture melts into the tile.
                    shaderCallback: (rect) => const LinearGradient(
                      colors: [Color(0x00000000), Color(0xFF000000)],
                      stops: [0, 0.5],
                    ).createShader(rect),
                    child: Image.asset(
                      item.art!,
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(item.icon, size: 22, color: tint),
                const SizedBox(height: 8),
                _OneLine(tr(item.title), _text(p.ink, 14, FontWeight.w700)),
                const SizedBox(height: 2),
                Text(tr(item.body), maxLines: 2, style: _text(p.soft, 10.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A sky over a city's skyline, for the top of the ask: dusk at night, a
/// bright morning by day. [ground] is how far up from the bottom the
/// skyline stands.
class _CityPainter extends CustomPainter {
  final bool dark;
  final double ground;
  const _CityPainter(this.dark, {required this.ground});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final horizon = size.height - ground;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [
                  Color(0xFF062234),
                  Color(0xFF0A3550),
                  Color(0xFF58435A),
                  Color(0xFFD9803D),
                ]
              : const [
                  Color(0xFFC9E6F7),
                  Color(0xFFE4F3FB),
                  Color(0xFFFFEBD3),
                  Color(0xFFFFD9AE),
                ],
          stops: [0, 0.45, 0.8, horizon / size.height],
        ).createShader(rect),
    );
    _clouds(canvas, size);
    final base = dark ? const Color(0xFF071C2B) : const Color(0xFFAFC6D6);
    // Under the skyline, the ground it stands on.
    final groundRect = Rect.fromLTRB(0, horizon, size.width, size.height);
    canvas.drawRect(
      groundRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [base, base.withValues(alpha: 0.55)]
              : [
                  const Color(0xFFDCEBF3),
                  const Color(0xFFF3F9FC).withValues(alpha: 0.0),
                ],
        ).createShader(groundRect),
    );
    // The skyline, the same on every draw.
    final random = math.Random(7);
    final window = dark
        ? const Color(0xFFFFC96B).withValues(alpha: 0.7)
        : Colors.white.withValues(alpha: 0.7);
    var x = 0.0;
    while (x < size.width) {
      final width = 12 + random.nextDouble() * 18;
      final height = 8 + random.nextDouble() * 30;
      final top = horizon - height;
      // By day the towers are lighter the further they stand.
      final tower = dark
          ? base
          : Color.lerp(
              const Color(0xFFA9C2D4),
              const Color(0xFFCADBE6),
              random.nextDouble(),
            )!;
      canvas.drawRect(
        Rect.fromLTWH(x, top, width, height + 1),
        Paint()..color = tower,
      );
      for (var wy = top + 5; wy < horizon - 3; wy += 7) {
        for (var wx = x + 3; wx < x + width - 3; wx += 6) {
          if (random.nextDouble() < 0.22) {
            canvas.drawRect(
              Rect.fromLTWH(wx, wy, 2, 2.5),
              Paint()..color = window,
            );
          }
        }
      }
      x += width + random.nextDouble() * 3;
    }
    if (!dark) {
      // Trees along the water's edge.
      for (var tx = 0.0; tx < size.width; tx += 22 + random.nextDouble() * 18) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(tx, horizon + 1),
            width: 26 + random.nextDouble() * 14,
            height: 12,
          ),
          Paint()..color = const Color(0xFF9CCB9C).withValues(alpha: 0.85),
        );
      }
    }
  }

  /// Soft clouds in the upper corners.
  void _clouds(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = (dark ? const Color(0xFF5A7A99) : Colors.white).withValues(
        alpha: dark ? 0.22 : 0.85,
      )
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    for (final (fx, fy, w, h) in const [
      (0.02, 0.2, 150.0, 46.0),
      (0.14, 0.3, 120.0, 38.0),
      (0.92, 0.22, 160.0, 48.0),
      (0.8, 0.32, 110.0, 36.0),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * fx, size.height * fy),
          width: w,
          height: h,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CityPainter old) =>
      old.dark != dark || old.ground != ground;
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
                            vitals.city == null
                                ? tr(located ? 'Your location' : 'Location')
                                : localName(vitals.city!),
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
                          ? tr('Tap to allow location')
                          : tr(look.label),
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
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.eco_rounded,
                                  size: 17,
                                  color: air.light,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tr('AQI'),
                                  style: _text(
                                    Colors.white,
                                    13,
                                    FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // The scale, for a reader who does not know what the
                        // number means. At the card's far right.
                        GestureDetector(
                          key: const ValueKey('aqi-info'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _showAqiScale(context, vitals.aqi),
                          child: const Padding(
                            padding: EdgeInsets.fromLTRB(8, 2, 0, 2),
                            child: Icon(
                              Icons.info_outline_rounded,
                              size: 17,
                              color: Colors.white,
                            ),
                          ),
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
                        tr(air.label),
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

/// One band of the air quality scale, as the info sheet lists it.
class _AqiBand {
  final String range, name, advice;

  /// An index inside the band, to borrow its colours from [_AirLevel].
  final int sample;
  const _AqiBand(this.range, this.name, this.advice, this.sample);
}

const _aqiBands = [
  _AqiBand('0 – 50', 'Good', 'Air is clean. Enjoy the outdoors.', 25),
  _AqiBand(
    '51 – 100',
    'Moderate',
    'Acceptable. Unusually sensitive people may feel it.',
    75,
  ),
  _AqiBand(
    '101 – 150',
    'Unhealthy for sensitive groups',
    'Children, elderly and people with asthma or heart disease should cut down outdoor effort.',
    125,
  ),
  _AqiBand(
    '151 – 200',
    'Unhealthy',
    'Everyone may feel effects. Limit long time outdoors.',
    175,
  ),
  _AqiBand(
    '201 – 300',
    'Very unhealthy',
    'Health warning. Avoid outdoor exercise; wear a mask outside.',
    250,
  ),
  _AqiBand(
    '301 and above',
    'Hazardous',
    'Emergency conditions. Stay indoors with windows closed.',
    350,
  ),
];

/// The air quality scale in a sheet, with the reader's own band marked.
void _showAqiScale(BuildContext context, int? aqi) {
  final p = _Palette.of(context);
  final mine = aqi == null ? null : _AirLevel.of(aqi).label;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheet) => SafeArea(
      // Scrolls where the lines, longer in another language, outgrow the screen.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: p.soft.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr('Air Quality Index'),
              style: _text(p.ink, 18, FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              tr('US AQI: the higher the number, the worse the air.'),
              style: _text(p.soft, 12.5),
            ),
            const SizedBox(height: 10),
            for (final band in _aqiBands) _aqiRow(p, band, mine),
          ],
        ),
      ),
    ),
  );
}

Widget _aqiRow(_Palette p, _AqiBand band, String? mine) {
  final level = _AirLevel.of(band.sample);
  final here = mine == level.label;
  return Container(
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    decoration: BoxDecoration(
      color: here ? level.colour.withValues(alpha: 0.16) : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: here ? level.colour : p.edge,
        width: here ? 1.5 : 1,
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.only(top: 3),
          decoration: BoxDecoration(
            color: level.colour,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${tr(band.name)} · ${tr(band.range)}${here ? '  ${tr('(you are here)')}' : ''}',
                style: _text(p.ink, 13, FontWeight.w700),
              ),
              const SizedBox(height: 1),
              Text(tr(band.advice), style: _text(p.soft, 12)),
            ],
          ),
        ),
      ],
    ),
  );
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
        Expanded(
          child: _OneLine(tr(title), _text(p.ink, 13.5, FontWeight.w700)),
        ),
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
            _OneLine(tr(name), _text(p.soft, 11.5)),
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
        Expanded(flex: 10, child: _OneLine(tr(name), _text(p.soft, 10.5))),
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

class _QuickPulse extends StatelessWidget {
  final _Palette p;
  final Vitals vitals;

  /// When the figures were last read, e.g. "Updated 19 min ago".
  final String updated;
  const _QuickPulse(this.p, this.vitals, this.updated);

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
            child: Text(tr(name), style: _text(p.soft, 11.5)),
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
              Text(tr('Quick Pulse'), style: _text(p.ink, 16, FontWeight.w800)),
            ],
          ),
          const SizedBox(width: 8),
          // Small and plain, in room the title row had spare.
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: _OneLine(updated, _text(p.soft, 11)),
            ),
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
            'Petrol',
            vitals.readings['petrol'] == null
                ? '—'
                : trf('{price}/L', {
                    'price': _rupees(vitals.readings['petrol'], 2),
                  }),
            const Color(0xFFE5484D),
          ),
          _tile(
            const Icon(
              Icons.local_gas_station_rounded,
              size: 26,
              color: Color(0xFFF2A33A),
            ),
            'Diesel',
            vitals.readings['diesel'] == null
                ? '—'
                : trf('{price}/L', {
                    'price': _rupees(vitals.readings['diesel'], 2),
                  }),
            const Color(0xFFE08A12),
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
                : trf('{price}/bbl', {
                    'price': _dollars(vitals.readings['crude'], 2),
                  }),
            const Color(0xFF1D8FE0),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        spacing: 8,
        children: [
          _tile(
            const Icon(
              Icons.umbrella_rounded,
              size: 26,
              color: Color(0xFF4FB3FF),
            ),
            'Rain · UV',
            vitals.rain == null && vitals.uv == null
                ? '—'
                : '${vitals.rain ?? '—'}% · ${vitals.uv?.round() ?? '—'}',
            const Color(0xFF2F9BFF),
          ),
          _tile(
            const Icon(
              Icons.propane_tank_rounded,
              size: 26,
              color: Color(0xFFFF8A3D),
            ),
            'LPG 14.2 kg',
            _rupees(vitals.readings['lpg'], 2),
            const Color(0xFFE8702A),
          ),
          _tile(
            const Icon(Icons.eco_rounded, size: 26, color: Color(0xFF35E0A1)),
            'CNG',
            vitals.readings['cng'] == null
                ? '—'
                : trf('{price}/kg', {
                    'price': _rupees(vitals.readings['cng'], 2),
                  }),
            const Color(0xFF1FB58A),
          ),
          _tile(
            const Icon(Icons.air_rounded, size: 26, color: Color(0xFF8FA8FF)),
            'Humidity · Wind',
            vitals.humidity == null && vitals.wind == null
                ? '—'
                : '${vitals.humidity ?? '—'}% · '
                      '${trf('{speed} km/h', {'speed': '${vitals.wind?.round() ?? '—'}'})}',
            const Color(0xFF6C7BE0),
          ),
        ],
      ),
    ],
  );
}

class _Upcoming extends StatefulWidget {
  final _Palette p;
  const _Upcoming(this.p);

  @override
  State<_Upcoming> createState() => _UpcomingState();
}

/// "Trending Pulse": the Pulse page's first five events, in the
/// server's own order, ended or not, each with its small photo and opening its event page.
class _UpcomingState extends State<_Upcoming> {
  /// How many events the block lists, and the side of each one's photo.
  static const _shown = 5;
  static const _photo = 36.0;

  static const _tints = [
    Color(0xFF1FB8A6),
    Color(0xFFD9538F),
    Color(0xFF2F9BFF),
    Color(0xFFE8A33D),
    Color(0xFF8B7CF6),
  ];

  List<PulseEvent> _events = const [];

  /// Until the first answer comes, the block shows its shape, shimmering.
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Timer? _again;

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  Future<void> _load([int attempt = 0]) async {
    // A read that fails is tried again a few times: one slow or failed answer
    // should not leave the block missing for the rest of the visit.
    try {
      final all = await PulseEvent.load();
      if (!mounted) return;
      if (all.isNotEmpty) {
        setState(() {
          _events = all.take(_shown).toList();
          _loading = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted && _loading) setState(() => _loading = false);
    if (attempt < 2 && mounted) {
      _again = Timer(retryAfter, () => _load(attempt + 1));
    }
  }

  /// How long to wait before reading Pulse again.
  @visibleForTesting
  static Duration retryAfter = const Duration(seconds: 4);

  _Palette get p => widget.p;

  /// A row's shape while the events are on their way.
  Widget _placeholder() => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        _Shimmer(p, width: _photo, height: _photo, radius: 10),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Shimmer(p, width: 170, height: 12, radius: 6),
              const SizedBox(height: 7),
              _Shimmer(p, width: 110, height: 10, radius: 5),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _row(PulseEvent e, Color tint) {
    return InkWell(
      onTap: () => openPulseEvent(context, e),
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            Container(
              width: _photo,
              height: _photo,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Color.alphaBlend(tint.withValues(alpha: 0.25), p.card),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tint.withValues(alpha: 0.6)),
              ),
              child: PulsePhoto(
                imageUrl: e.picture,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) =>
                    Image.asset(e.fallbackImage, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _OneLine(e.title, _text(p.ink, 13, FontWeight.w600)),
                  _OneLine(
                    (e.tagline?.trim().isNotEmpty ?? false)
                        ? e.tagline!.trim()
                        : e.when,
                    _text(p.soft, 11.5),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: p.soft),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_events.isEmpty && !_loading) return const SizedBox.shrink();
    return _Box(
      p,
      edge: p.cyan.withValues(alpha: 0.4),
      padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
      // Given more height than it needs (a tall phone, see _FillToBottom),
      // the rows spread evenly down the box rather than leave a gap below.
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Icon(Icons.bolt_rounded, size: 19, color: p.cyan),
                const SizedBox(width: 8),
                Expanded(
                  child: _OneLine(
                    tr('Trending Pulse'),
                    _text(p.ink, 15.5, FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          if (_events.isEmpty)
            for (var i = 0; i < _shown; i++) _placeholder()
          else
            for (var i = 0; i < _events.length; i++)
              _row(_events[i], _tints[i % _tints.length]),
        ],
      ),
    );
  }
}

/// A light sweeping across the place of something still loading.
class _Shimmer extends StatefulWidget {
  final _Palette p;
  final double width, height, radius;
  const _Shimmer(
    this.p, {
    required this.width,
    required this.height,
    required this.radius,
  });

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
    final base = widget.p.soft.withValues(alpha: 0.16);
    final light = widget.p.soft.withValues(alpha: 0.38);
    return AnimatedBuilder(
      animation: _sweep,
      builder: (_, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-3 + 4 * _sweep.value, 0),
            end: Alignment(-1 + 4 * _sweep.value, 0),
            colors: [base, light, base],
          ),
        ),
      ),
    );
  }
}

/// The page in two parts, the cards and then Trending Pulse, at least
/// [minHeight] tall: each part at its own height, and the last one stretched
/// to whatever is left, so on a tall phone the page reaches the bottom. The
/// first part is never stretched or squeezed, and a page taller than
/// [minHeight] keeps its own height (the page shrinks it to fit).
class _FillToBottom extends MultiChildRenderObjectWidget {
  final double minHeight;
  const _FillToBottom({required this.minHeight, required super.children})
    : assert(children.length == 2);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFillToBottom(minHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFillToBottom renderObject,
  ) => renderObject.minHeight = minHeight;
}

class _FillParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFillToBottom extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FillParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FillParentData> {
  _RenderFillToBottom(this._minHeight);

  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FillParentData) {
      child.parentData = _FillParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final top = firstChild!;
    final rest = childAfter(top)!;
    final free = BoxConstraints.tightFor(width: width);
    top.layout(free, parentUsesSize: true);
    rest.layout(free, parentUsesSize: true);
    final left = _minHeight - top.size.height;
    if (rest.size.height < left) {
      rest.layout(
        BoxConstraints.tightFor(width: width, height: left),
        parentUsesSize: true,
      );
    }
    (rest.parentData! as _FillParentData).offset = Offset(0, top.size.height);
    size = constraints.constrain(
      Size(width, top.size.height + rest.size.height),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
