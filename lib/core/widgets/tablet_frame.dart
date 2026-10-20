import 'package:flutter/material.dart';

/// Keeps the phone layout from stretching across a tablet.
///
/// Every screen is designed for a phone. Laid out across a tablet as-is,
/// cards, tables and rows stretch edge to edge and the screens read as half
/// empty. On a screen wider than [maxWidth], this frame lays the app out in a
/// centred column [maxWidth] wide over [background], and tells the screens
/// inside (through [MediaQuery]) that the screen is that column, so they lay
/// out for it. Nothing about how a component looks changes: no sizes, text
/// or colours, only the width the screens are given.
///
/// Phones, never this wide in the app's portrait orientation, pass straight
/// through.
class TabletFrame extends StatelessWidget {
  final Widget child;
  final Color background;

  const TabletFrame({super.key, required this.child, required this.background});

  /// A little wider than the largest phone, so screens keep the proportions
  /// they were designed with.
  static const double maxWidth = 600;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= maxWidth) return child;
    return ColoredBox(
      color: background,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: MediaQuery(
            data: media.copyWith(size: Size(maxWidth, media.size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}
