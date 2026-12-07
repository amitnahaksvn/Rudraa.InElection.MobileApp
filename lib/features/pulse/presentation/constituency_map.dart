import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/widgets/civic_widgets.dart';
import '../data/election_map.dart';

/// A state drawn seat by seat, each filled by [colorOf]; pinch to zoom, tap a
/// seat to pick it.
class ConstituencyMap extends StatelessWidget {
  final ElectionMap map;
  final Color Function(int seat) colorOf;
  final int? selected;
  final ValueChanged<int> onTap;

  const ConstituencyMap({
    super.key,
    required this.map,
    required this.colorOf,
    required this.onTap,
    this.selected,
  });

  /// Each seat's outline, fitted to [size] with north up.
  Map<int, Path> _paths(Size size) {
    final points = [
      for (final rings in map.seats.values)
        for (final ring in rings) ...ring,
    ];
    if (points.isEmpty) return const {};
    final west = points.map((p) => p.dx).reduce(math.min);
    final east = points.map((p) => p.dx).reduce(math.max);
    final south = points.map((p) => p.dy).reduce(math.min);
    final north = points.map((p) => p.dy).reduce(math.max);
    // A degree of longitude is narrower than one of latitude this far north.
    final narrow = math.cos((south + north) / 2 * math.pi / 180);
    final scale = math.min(
      size.width / ((east - west) * narrow),
      size.height / (north - south),
    );
    final left = (size.width - (east - west) * narrow * scale) / 2;
    final top = (size.height - (north - south) * scale) / 2;
    Offset place(Offset p) => Offset(
      left + (p.dx - west) * narrow * scale,
      top + (north - p.dy) * scale,
    );
    return {
      for (final seat in map.seats.entries)
        seat.key: seat.value.fold(
          Path(),
          (path, ring) =>
              path..addPolygon([for (final p in ring) place(p)], true),
        ),
    };
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final paths = _paths(box.biggest);
      return InteractiveViewer(
        maxScale: 8,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (tap) {
            for (final seat in paths.entries) {
              if (seat.value.contains(tap.localPosition)) {
                onTap(seat.key);
                return;
              }
            }
          },
          child: CustomPaint(
            size: box.biggest,
            painter: _MapPainter(
              paths,
              colorOf,
              selected,
              civicColors(context).surface,
              civicColors(context).ink,
            ),
          ),
        ),
      );
    },
  );
}

class _MapPainter extends CustomPainter {
  final Map<int, Path> paths;
  final Color Function(int seat) colorOf;
  final int? selected;

  final Color between, picked;

  const _MapPainter(
    this.paths,
    this.colorOf,
    this.selected,
    this.between,
    this.picked,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = between;
    for (final seat in paths.entries) {
      canvas
        ..drawPath(seat.value, Paint()..color = colorOf(seat.key))
        ..drawPath(seat.value, edge);
    }
    final chosen = paths[selected];
    if (chosen != null) {
      canvas
        ..drawShadow(chosen, Colors.black, 6, false)
        ..drawPath(chosen, Paint()..color = colorOf(selected!))
        ..drawPath(
          chosen,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = picked,
        );
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => true;
}
