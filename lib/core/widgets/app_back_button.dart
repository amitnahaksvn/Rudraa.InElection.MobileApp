import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import 'back_icon.dart';
import 'civic_widgets.dart';

/// The app's one back button: a 40-point circle holding the thin chevron, the
/// same on every screen. Only its tone changes with what it sits on:
///
/// * [onPhoto] (a photograph, or a dark page): a dark translucent disc and a
///   white chevron, readable on anything.
/// * otherwise (a plain page): the page's surface, hairline edge and ink.
///
/// Pages drawn on a scaled grid (a `FittedBox`) pass that grid's [scale], so
/// the button still comes out the same size on the screen.
class AppBackButton extends StatelessWidget {
  /// What the button does; by default it leaves the page.
  final VoidCallback? onPressed;

  /// Spoken and shown on long-press; "Back" unless the page says more.
  final String? tooltip;

  /// Dark disc with a white chevron, for a photo or a dark page.
  final bool onPhoto;

  /// The drawing scale of a scaled grid; 1 on an ordinary page.
  final double scale;

  /// A bare chevron in this colour, with no disc: for a page whose design has
  /// one. Same size and touch area as the button.
  final Color? tint;

  /// The size on screen, in points.
  static const double diameter = 40;

  const AppBackButton({
    super.key,
    this.onPressed,
    this.tooltip,
    this.onPhoto = false,
    this.scale = 1,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final size = diameter / scale;
    final fill = tint != null
        ? Colors.transparent
        : (onPhoto ? const Color(0x73000000) : c.surface);
    final glyph = tint ?? (onPhoto ? Colors.white : c.ink);
    return Semantics(
      button: true,
      label: tooltip ?? tr('Back'),
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip ?? tr('Back'),
        child: Material(
          color: fill,
          shape: CircleBorder(
            side: onPhoto || tint != null
                ? BorderSide.none
                : BorderSide(color: c.border, width: 1 / scale),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed ?? () => Navigator.of(context).maybePop(),
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: BackIcon(size: 18 / scale, color: glyph),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
