import 'package:flutter/material.dart';

/// A heartbeat trace as a bedside monitor draws it: the line faint, with a
/// bright stretch and its dot sweeping along it again and again.
class Heartbeat extends StatefulWidget {
  final Color color;
  final double size;
  final double strokeWidth;

  /// Draws the line without the moving light, for a place that wants the
  /// icon and no motion.
  final bool still;

  /// Off in widget tests, which wait for every animation to end. A reader who
  /// asks the phone for less motion gets the still line too.
  static bool animate = true;

  const Heartbeat({
    super.key,
    required this.color,
    this.size = 24,
    this.strokeWidth = 1.8,
    this.still = false,
  });

  @override
  State<Heartbeat> createState() => _HeartbeatState();
}

class _HeartbeatState extends State<Heartbeat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  bool _still = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still =
        widget.still ||
        !Heartbeat.animate ||
        MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _TracePainter(
        _still ? null : _sweep,
        widget.color,
        widget.strokeWidth,
      ),
    ),
  );
}

class _TracePainter extends CustomPainter {
  final Animation<double>? sweep;
  final Color color;
  final double strokeWidth;

  _TracePainter(this.sweep, this.color, this.strokeWidth)
    : super(repaint: sweep);

  /// How much of the line is lit behind the dot.
  static const double _tail = 0.45;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24-unit grid, like the menu's other icons.
    canvas.scale(size.width / 24, size.height / 24);
    final line = Path()
      ..moveTo(1, 13)
      ..lineTo(6.5, 13)
      ..lineTo(9.2, 5)
      ..lineTo(13.8, 20)
      ..lineTo(16.5, 10)
      ..lineTo(18, 13)
      ..lineTo(23, 13);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final at = sweep?.value;
    if (at == null) {
      canvas.drawPath(line, pen);
      return;
    }
    canvas.drawPath(line, pen..color = color.withValues(alpha: 0.25));
    final trace = line.computeMetrics().first;
    // Runs a tail's length past the end, so the light leaves the line before
    // it starts again.
    final head = at * (1 + _tail) * trace.length;
    final lit = trace.extractPath(head - _tail * trace.length, head);
    canvas.drawPath(
      lit,
      Paint.from(pen)
        ..color = color
        ..strokeWidth = strokeWidth + 0.5,
    );
    final tip = trace.getTangentForOffset(head)?.position;
    if (tip != null && head <= trace.length) {
      canvas.drawCircle(
        tip,
        3.2,
        Paint()
          ..color = color.withValues(alpha: 0.6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
      canvas.drawCircle(tip, 1.5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.color != color ||
      old.sweep != sweep ||
      old.strokeWidth != strokeWidth;
}
