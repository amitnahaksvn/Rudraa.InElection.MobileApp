import 'package:flutter/material.dart';

/// A destination's icon: white on a tile of its two colours, lit from above
/// and glowing beneath.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final List<Color> tint;
  final double size;
  const IconBadge({
    super.key,
    required this.icon,
    required this.tint,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.3),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: tint,
      ),
      boxShadow: [
        BoxShadow(
          color: tint.first.withValues(alpha: 0.45),
          blurRadius: size * 0.3,
          offset: Offset(0, size * 0.12),
        ),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.3),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.center,
        colors: [
          Colors.white.withValues(alpha: 0.28),
          Colors.white.withValues(alpha: 0),
        ],
      ),
    ),
    child: Icon(icon, color: Colors.white, size: size * 0.54),
  );
}

/// The light a destination casts on its card, from the top right corner.
class CardGlow extends StatelessWidget {
  final Color color;
  const CardGlow(this.color, {super.key});

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(1, -1),
            radius: 1.25,
            colors: [color.withValues(alpha: 0.26), color.withValues(alpha: 0)],
          ),
        ),
      ),
    ),
  );
}

/// A destination's icon again, huge and faint, tilted into a card's corner.
class CardWatermark extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const CardWatermark({
    super.key,
    required this.icon,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => Positioned(
    right: -size * 0.16,
    bottom: -size * 0.2,
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: -0.2,
          child: Icon(icon, size: size, color: color.withValues(alpha: 0.11)),
        ),
      ),
    ),
  );
}
