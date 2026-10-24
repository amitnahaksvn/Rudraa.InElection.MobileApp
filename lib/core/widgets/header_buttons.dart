import 'package:flutter/material.dart';

import 'civic_widgets.dart';

/// A round, filled button for a sheet's or page's header: 40pt across so it is
/// easy to find and to hit, with its icon at 22pt, where a bare icon button is
/// a small mark beside a headline.
///
/// Fixed in size, not in words, so a headline in Hindi, Telugu or Odia keeps
/// the width beside it whatever the language of the labels: a button with a
/// word in it took as much as half the row and left the headline a narrow
/// column of one or two words to a line.
class HeaderButton extends StatelessWidget {
  static const double size = 40;

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// The icon and, tinted, the fill; the theme's own ink where null.
  final Color? color;

  /// Filled solid rather than tinted: the button is switched on.
  final bool selected;

  /// What the icon is drawn in when [selected].
  final Color? onSelected;

  const HeaderButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.selected = false,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final tone = color ?? c.ink;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: selected ? true : null,
        label: tooltip,
        excludeSemantics: true,
        child: Material(
          color: selected ? tone : tone.withValues(alpha: 0.12),
          shape: CircleBorder(
            side: BorderSide(
              color: selected ? tone : tone.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
          child: InkResponse(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            radius: size / 2 + 4,
            child: SizedBox.square(
              dimension: size,
              child: Icon(
                icon,
                size: 22,
                color: selected ? (onSelected ?? c.onAccent) : tone,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The close button at the end of a sheet's or page's header.
class HeaderCloseButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  const HeaderCloseButton({
    super.key,
    required this.tooltip,
    this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) => HeaderButton(
    icon: Icons.close_rounded,
    tooltip: tooltip,
    color: color,
    onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
  );
}
