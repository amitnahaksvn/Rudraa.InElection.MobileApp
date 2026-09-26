import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../data/india_geo.dart';

/// Draws the states of India from simplified outlines, fills each by the colour
/// returned from [colorOf], and reports taps on a state via [onTapState].
///
/// Coordinates arrive in lng/lat; we project them with a simple equirectangular
/// transform (longitude scaled by cos(midLatitude) to limit east–west stretch),
/// fit to the available size, and flip the Y axis so north points up.
class IndiaMap extends StatelessWidget {
  final List<StateShape> shapes;

  /// Resolves the fill colour for a state, keyed by its normalised name.
  final Color Function(String normName) colorOf;

  /// Called with the normalised name of the tapped state.
  final ValueChanged<String> onTapState;

  /// Currently selected state (normalised name), drawn with emphasis.
  final String? selectedState;

  final Color borderColor;
  final Color highlightColor;

  const IndiaMap({
    super.key,
    required this.shapes,
    required this.colorOf,
    required this.onTapState,
    this.selectedState,
    this.borderColor = Colors.white,
    this.highlightColor = const Color(0xFF161B2E),
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final entries = _project(shapes, size);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Fire on tap-*up* (a completed tap) rather than tap-down, so a
          // horizontal swipe over the map — used to step through election years
          // by the parent — is never mistaken for a state selection.
          onTapUp: (d) {
            // Iterate in reverse so the last-painted (topmost) state wins.
            for (final e in entries.reversed) {
              if (e.path.contains(d.localPosition)) {
                onTapState(e.normName);
                return;
              }
            }
          },
          child: CustomPaint(
            size: size,
            painter: _IndiaPainter(
              entries: entries,
              colorOf: colorOf,
              selected: selectedState,
              borderColor: borderColor,
              highlightColor: highlightColor,
            ),
          ),
        );
      },
    );
  }
}

class _StatePath {
  final String name;
  final String normName;
  final Path path;
  _StatePath(this.name, this.normName, this.path);
}

List<_StatePath> _project(List<StateShape> shapes, Size size) {
  double minLng = double.infinity, maxLng = -double.infinity;
  double minLat = double.infinity, maxLat = -double.infinity;
  for (final s in shapes) {
    for (final ring in s.rings) {
      for (final p in ring) {
        if (p.dx < minLng) minLng = p.dx;
        if (p.dx > maxLng) maxLng = p.dx;
        if (p.dy < minLat) minLat = p.dy;
        if (p.dy > maxLat) maxLat = p.dy;
      }
    }
  }
  if (minLng == double.infinity) return const [];

  final midLatRad = ((minLat + maxLat) / 2) * math.pi / 180.0;
  final kx = math.cos(midLatRad);
  final pMinX = minLng * kx;
  final spanX = (maxLng - minLng) * kx;
  final spanY = maxLat - minLat;
  const pad = 8.0;
  final scale = math.min(
    (size.width - pad * 2) / spanX,
    (size.height - pad * 2) / spanY,
  );
  final offX = (size.width - spanX * scale) / 2;
  final offY = (size.height - spanY * scale) / 2;

  Offset proj(Offset ll) => Offset(
    (ll.dx * kx - pMinX) * scale + offX,
    (maxLat - ll.dy) * scale + offY, // flip Y: north up
  );

  final result = <_StatePath>[];
  for (final s in shapes) {
    final path = Path();
    for (final ring in s.rings) {
      if (ring.isEmpty) continue;
      final first = proj(ring.first);
      path.moveTo(first.dx, first.dy);
      for (var i = 1; i < ring.length; i++) {
        final pt = proj(ring[i]);
        path.lineTo(pt.dx, pt.dy);
      }
      path.close();
    }
    result.add(_StatePath(s.name, normaliseStateName(s.name), path));
  }
  return result;
}

class _IndiaPainter extends CustomPainter {
  final List<_StatePath> entries;
  final Color Function(String) colorOf;
  final String? selected;
  final Color borderColor;
  final Color highlightColor;

  _IndiaPainter({
    required this.entries,
    required this.colorOf,
    required this.selected,
    required this.borderColor,
    required this.highlightColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeJoin = StrokeJoin.round
      ..color = borderColor;

    for (final e in entries) {
      canvas.drawPath(e.path, Paint()..color = colorOf(e.normName));
      canvas.drawPath(e.path, border);
    }

    if (selected != null) {
      for (final e in entries) {
        if (e.normName != selected) continue;
        canvas.drawPath(e.path, Paint()..color = colorOf(e.normName));
        canvas.drawPath(
          e.path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeJoin = StrokeJoin.round
            ..color = highlightColor,
        );
        break;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IndiaPainter old) =>
      old.selected != selected ||
      old.entries != entries ||
      old.borderColor != borderColor ||
      old.highlightColor != highlightColor ||
      old.colorOf != colorOf;
}
