import 'package:flutter/material.dart';

/// The icons of a summit's pages, solid and rounded as its design draws them.
/// A name with no drawing here is one of the app's usual icons.
class SummitIcon extends StatelessWidget {
  final String name;

  /// About how wide it is; a wide icon, such as `people`, is a little more, so
  /// that icons side by side look one size.
  final double size;
  final Color color;

  const SummitIcon(
    this.name, {
    super.key,
    required this.size,
    required this.color,
  });

  static const _usual = <String, IconData>{
    'globe': Icons.public_rounded,
    'handshake': Icons.handshake_rounded,
    'bolt': Icons.bolt_rounded,
    'food': Icons.agriculture_rounded,
    'flag': Icons.flag_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final drawn = _drawn[name];
    if (drawn == null) {
      // These leave a sixth of their box empty.
      return Icon(
        _usual[name] ?? Icons.star_rounded,
        color: color,
        size: size * 1.2,
      );
    }
    final (scale, tall, path) = drawn;
    final wide = size * scale;
    return CustomPaint(
      size: Size(wide, wide * tall / 100),
      painter: _IconPainter(path, color),
    );
  }
}

/// Each icon's width against the size asked for, and its path on a grid 100
/// wide with the height given.
final _drawn = <String, (double, double, Path)>{
  'people': (1.2, 63, _people()),
  'south': (1, 88, _south()),
  'growth': (0.87, 96, _growth()),
  'leaf': (0.88, 104, _leaf()),
  'chip': (1, 100, _chip()),
  'coins': (1.06, 97, _coins()),
  'institution': (0.97, 96, _institution()),
  'calendar': (1, 104, _calendar()),
  'pin': (1, 128, _pin()),
  'quote': (1, 84, _quote()),
};

class _IconPainter extends CustomPainter {
  final Path path;
  final Color color;
  const _IconPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.color != color || old.path != path;
}

Path _less(Path a, Path b) => Path.combine(PathOperation.difference, a, b);
Path _with(Path a, Path b) => Path.combine(PathOperation.union, a, b);

Path _all(Iterable<Path> parts) => parts.reduce(_with);

Path _circle(double x, double y, double r) =>
    Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

Path _box(double l, double t, double r, double b, double round) =>
    Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(round)));

/// A person's shoulders: round over the top, nearly square at the foot.
Path _bust(double l, double t, double r, double b) => Path()
  ..addRRect(
    RRect.fromLTRBAndCorners(
      l,
      t,
      r,
      b,
      topLeft: Radius.elliptical((r - l) / 2, (b - t) * 0.8),
      topRight: Radius.elliptical((r - l) / 2, (b - t) * 0.8),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    ),
  );

/// A line drawn as the shape it covers, round at its ends.
Path _line(double x1, double y1, double x2, double y2, double width) {
  final along = Offset(x2 - x1, y2 - y1);
  final side = Offset(-along.dy, along.dx) / along.distance * (width / 2);
  final a = Offset(x1, y1), b = Offset(x2, y2);
  return _all([
    Path()..addPolygon([a + side, b + side, b - side, a - side], true),
    _circle(x1, y1, width / 2),
    _circle(x2, y2, width / 2),
  ]);
}

Path _people() => _all([
  _less(
    _with(_bust(0, 37, 40, 63), _bust(60, 37, 100, 63)),
    _bust(20.5, 30.5, 79.5, 72),
  ),
  _circle(19.5, 23, 10),
  _circle(80.5, 23, 10),
  _circle(50, 15, 15),
  _bust(25, 35, 75, 63),
]);

/// Four people, one of them a child in front.
Path _south() => _all([
  _less(
    _with(_bust(0, 54, 45, 88), _bust(55, 54, 100, 88)),
    _with(_circle(50, 54, 10.5), _bust(37.5, 60, 62.5, 96)),
  ),
  _circle(50, 16, 16),
  _circle(22, 35, 13.5),
  _circle(78, 35, 13.5),
  _circle(50, 54, 7.5),
  _bust(41, 64, 59, 88),
]);

Path _growth() => _all([
  for (final (i, tall) in const [36.0, 55.0, 70.0, 96.0].indexed)
    _box(i * 27.4, 96 - tall, i * 27.4 + 17.8, 96, 5),
]);

Path _leaf() {
  final leaf = Path()
    ..moveTo(95, 0.5)
    ..cubicTo(99, -1, 100, 4, 100, 12)
    ..cubicTo(100, 60, 76, 90, 40, 90)
    ..cubicTo(28, 90, 18, 86, 11, 77)
    ..cubicTo(4, 69, 1, 62, 1, 53)
    ..cubicTo(1, 27, 23, 13, 46, 11.5)
    ..cubicTo(66, 10, 82, 7, 95, 0.5)
    ..close();
  // The vein runs in from the edge and thins to a point.
  final vein = Path()
    ..moveTo(6, 82)
    ..cubicTo(15, 54, 38, 33, 67, 28)
    ..cubicTo(45, 39, 28, 56, 21, 82)
    ..close();
  return _with(_less(leaf, vein), _line(6.5, 98.5, 20, 77, 9.5));
}

Path _chip() => _all([
  _less(_box(13, 13, 87, 87, 11), _box(24, 24, 76, 76, 3)),
  _less(_box(33.5, 33.5, 66.5, 66.5, 4), _box(43, 43, 57, 57, 3)),
  for (final at in const [32.0, 50.0, 68.0]) ...[
    _box(at - 4, 0, at + 4, 18, 4),
    _box(at - 4, 82, at + 4, 100, 4),
    _box(0, at - 4, 18, at + 4, 4),
    _box(82, at - 4, 100, at + 4, 4),
  ],
]);

/// Two piles of coins seen a little from above, one in front of the other.
Path _coins() {
  const wide = 60.0, tall = 30.0, coin = 15.5, line = 7.0;
  Path oval(double x, double y, double grow) =>
      Path()..addOval(Rect.fromLTWH(x, y, wide, tall).inflate(grow));
  Path pile(double x, double y, int coins, double grow) => _all([
    for (var i = 0; i <= coins; i++) oval(x, y + i * coin, grow),
    Path()..addRect(
      Rect.fromLTRB(
        x - grow,
        y + tall / 2,
        x + wide + grow,
        y + tall / 2 + coins * coin,
      ),
    ),
  ]);
  Path drawn(double x, double y, int coins) {
    // Each coin's rim shows under the one on top of it.
    var path = _less(oval(x, y, 0), oval(x, y, -line));
    for (var i = 1; i <= coins; i++) {
      final above = pile(x, y + (i - 1) * coin, 1, -line);
      final rim = _less(pile(x, y + (i - 1) * coin, 1, 0), above);
      path = _with(path, _less(rim, oval(x, y + (i - 1) * coin, -line)));
    }
    return path;
  }

  return _with(_less(drawn(40, 0, 3), pile(0, 36, 2, 5)), drawn(0, 36, 2));
}

Path _institution() => _all([
  _less(
    Path()
      ..moveTo(46, 1.5)
      ..quadraticBezierTo(50, -1, 54, 1.5)
      ..lineTo(92, 23)
      ..quadraticBezierTo(94.5, 24.5, 94.5, 28)
      ..quadraticBezierTo(94.5, 33, 90, 33)
      ..lineTo(10, 33)
      ..quadraticBezierTo(5.5, 33, 5.5, 28)
      ..quadraticBezierTo(5.5, 24.5, 8, 23)
      ..close(),
    _circle(50, 18.5, 5),
  ),
  for (final x in const [22.5, 50.0, 77.5]) _box(x - 6.5, 38, x + 6.5, 74, 2),
  _box(12, 69.5, 88, 79.5, 3),
  _box(0, 85, 100, 96, 4),
]);

Path _calendar() => _all([
  _less(_box(0, 11, 100, 104, 12), _box(12.5, 36, 87.5, 91.5, 4)),
  _box(20, 0, 30, 22, 5),
  _box(70, 0, 80, 22, 5),
  for (final x in const [32.0, 50.0, 68.0])
    for (final y in const [54.0, 74.0])
      _box(x - 5.5, y - 5.5, x + 5.5, y + 5.5, 2.5),
]);

Path _pin() => _less(
  Path()
    ..moveTo(50, 128)
    ..cubicTo(38, 116, 0, 80, 0, 50)
    ..arcToPoint(const Offset(100, 50), radius: const Radius.circular(50))
    ..cubicTo(100, 80, 62, 116, 50, 128)
    ..close(),
  _circle(50, 49, 14),
);

Path _quote() {
  Path mark(double x) => _with(
    _circle(x + 22.5, 61.5, 22),
    Path()
      ..moveTo(x + 0.5, 62)
      ..cubicTo(x, 32, x + 14, 8, x + 39, 0)
      ..cubicTo(x + 43, -1, x + 45, 4, x + 42, 7)
      ..cubicTo(x + 32, 14, x + 24, 25, x + 23, 42)
      ..close(),
  );
  return _with(mark(0), mark(55));
}
