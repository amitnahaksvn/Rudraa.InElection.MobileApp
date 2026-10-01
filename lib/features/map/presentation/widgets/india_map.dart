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

  /// States this returns true for are drawn striped in [hatchColor] rather
  /// than filled: places with nothing to show, set apart from every party.
  final bool Function(String normName)? hatchOf;
  final Color hatchColor;

  const IndiaMap({
    super.key,
    required this.shapes,
    required this.colorOf,
    required this.onTapState,
    this.selectedState,
    this.borderColor = Colors.white,
    this.highlightColor = const Color(0xFF161B2E),
    this.hatchOf,
    this.hatchColor = const Color(0xFF9AA0A6),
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
            // Islands, enclaves and thin strips are smaller than a finger:
            // each piece answers to a tap near it, the nearest winning.
            _StatePath? nearest;
            var best = double.infinity;
            for (final e in entries) {
              for (final r in e.smallParts) {
                if (!r.inflate(_reach).contains(d.localPosition)) continue;
                final dist = (r.center - d.localPosition).distanceSquared;
                if (dist < best) {
                  best = dist;
                  nearest = e;
                }
              }
            }
            if (nearest != null) onTapState(nearest.normName);
          },
          child: CustomPaint(
            size: size,
            painter: _IndiaPainter(
              entries: entries,
              colorOf: colorOf,
              selected: selectedState,
              borderColor: borderColor,
              highlightColor: highlightColor,
              hatchOf: hatchOf,
              hatchColor: hatchColor,
            ),
          ),
        );
      },
    );
  }
}

/// How far, in points, a tap may land from a small place and still reach it.
const _reach = 12.0;

class _StatePath {
  final String name;
  final String normName;
  final Path path;

  /// Centres of this shape's rings too small to see, drawn as dots.
  final List<Offset> islands;

  /// Bounds of this shape's rings too small to tap exactly.
  final List<Rect> smallParts;
  _StatePath(
    this.name,
    this.normName,
    this.path, [
    this.islands = const [],
    this.smallParts = const [],
  ]);
}

List<_StatePath> _project(List<StateShape> shapes, Size size) {
  double minLng = double.infinity, maxLng = -double.infinity;
  double minLat = double.infinity, maxLat = -double.infinity;
  // The map is fitted to the mainland; the islands, far to the south, are
  // drawn where they fall rather than shrinking everything to include them.
  final fitTo = shapes.where(
    (s) => !normaliseStateName(s.name).startsWith('andaman'),
  );
  for (final s in fitTo.isEmpty ? shapes : fitTo) {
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
  const pad = 2.0;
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
  Path ringsPath(List<List<Offset>> rings) {
    final path = Path();
    for (final ring in rings) {
      if (ring.isEmpty) continue;
      final first = proj(ring.first);
      path.moveTo(first.dx, first.dy);
      for (var i = 1; i < ring.length; i++) {
        final pt = proj(ring[i]);
        path.lineTo(pt.dx, pt.dy);
      }
      path.close();
    }
    return path;
  }

  for (final s in shapes) {
    var path = ringsPath(s.rings);
    // States that were one at the time are drawn as one, with no border
    // between today's parts.
    final members = s.members;
    if (members != null && members.length > 1) {
      path = members
          .map(ringsPath)
          .reduce((a, b) => Path.combine(PathOperation.union, a, b));
    }
    final islands = <Offset>[];
    final smallParts = <Rect>[];
    for (final ring in s.rings) {
      if (ring.isEmpty) continue;
      final r = ringsPath([ring]).getBounds();
      if (r.width < 3 && r.height < 3) islands.add(r.center);
      if (math.min(r.width, r.height) < 16) smallParts.add(r);
    }
    result.add(
      _StatePath(s.name, normaliseStateName(s.name), path, islands, smallParts),
    );
  }
  return result;
}

class _IndiaPainter extends CustomPainter {
  final List<_StatePath> entries;
  final Color Function(String) colorOf;
  final String? selected;
  final Color borderColor;
  final Color highlightColor;
  final bool Function(String)? hatchOf;
  final Color hatchColor;

  _IndiaPainter({
    required this.entries,
    required this.colorOf,
    required this.selected,
    required this.borderColor,
    required this.highlightColor,
    this.hatchOf,
    this.hatchColor = const Color(0xFF9AA0A6),
  });

  /// Diagonal stripes across [path], with an outline, in [hatchColor].
  void _hatch(Canvas canvas, Path path) {
    final b = path.getBounds();
    final line = Paint()
      ..color = hatchColor.withValues(alpha: 0.75)
      ..strokeWidth = 1.2;
    canvas.save();
    canvas.clipPath(path);
    const gap = 5.0;
    for (var x = b.left - b.height; x < b.right; x += gap) {
      canvas.drawLine(Offset(x, b.bottom), Offset(x + b.height, b.top), line);
    }
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round
        ..color = hatchColor,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeJoin = StrokeJoin.round
      ..color = borderColor;

    final hatched = <_StatePath>[];
    for (final e in entries) {
      final hatch = hatchOf?.call(e.normName) ?? false;
      final fill = Paint()..color = colorOf(e.normName);
      canvas.drawPath(e.path, fill);
      canvas.drawPath(e.path, border);
      if (hatch) hatched.add(e);
      // Islands smaller than a pixel still show, as small dots.
      final dot = hatch ? (Paint()..color = hatchColor) : fill;
      for (final island in e.islands) {
        canvas.drawCircle(island, 1.8, dot);
      }
    }
    // Striped states go on top, so their outline isn't cut by a neighbour's.
    for (final e in hatched) {
      _hatch(canvas, e.path);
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
      old.colorOf != colorOf ||
      old.hatchOf != hatchOf ||
      old.hatchColor != hatchColor;
}
