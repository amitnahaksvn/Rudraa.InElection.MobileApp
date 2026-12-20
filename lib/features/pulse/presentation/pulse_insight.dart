import 'package:flutter/material.dart';

import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/civic_widgets.dart';

/// The shared language of a Pulse insight: one calm card, a photograph with a
/// consistent shape, a clear headline, then short, comfortably spaced words.
///
/// It is deliberately presentation-only. The listing, the topic dashboard and
/// the editorial reader all draw from these tokens so a reader who taps a
/// Pulse card lands on a page that feels like the same story, only closer.
abstract final class PulseInsight {
  // ── The one-screen insight palette ─────────────────────────────────────
  // The story templates carry their own colour-blocked surfaces in both
  // app themes, like a printed magazine page: deep navy, warm cream, the
  // saffron highlight and the Civix teals. Text colours are always paired
  // with the surface they sit on, so contrast holds whichever theme the
  // reader is in.
  static const Color navy = Color(0xFF002336);
  static const Color navyDeep = Color(0xFF031B2A);
  static const Color navyPanel = Color(0xFF0A3049);
  static const Color cream = Color(0xFFFFF6E5);
  static const Color creamSoft = Color(0xFFF3EAD3);
  static const Color amber = Color(0xFFF5B544);
  static const Color amberDeep = Color(0xFF9A5C00);
  static const Color teal = Color(0xFF07759A);
  static const Color tealDeep = Color(0xFF055E7C);
  static const Color cyan = Color(0xFF2FB9D8);
  static const Color inkOnCream = Color(0xFF0B2233);
  static const Color softOnCream = Color(0xFF4E6575);
  static const Color creamSoftText = Color(0xFFB9CFDA);

  /// The page gutter. Wide enough that text never crowds the screen edge,
  /// narrow enough to keep a phone's line length generous.
  static const double gutter = 16;

  /// Padding inside an insight card.
  static const double cardPadding = 20;

  static const double cardRadius = 26;
  static const double photoRadius = 20;

  /// Photographs on insight cards share this shape, whatever the source crop.
  static const double photoAspect = 16 / 10;

  /// Reading text is never set smaller than this on a detail page.
  static const double bodySize = 16.5;
  static const double bodyHeight = 1.58;

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// The ground an insight card sits on. A touch deeper than the page in the
  /// dark theme, so the card reads as a card rather than a hole.
  static Color cardColor(BuildContext context) =>
      isDark(context) ? const Color(0xFF062B3E) : civicColors(context).surface;

  static Color ink(BuildContext context) => civicColors(context).ink;

  static Color soft(BuildContext context) => civicColors(context).inkSoft;

  static Color accent(BuildContext context) =>
      isDark(context) ? const Color(0xFF2FD8EA) : civicColors(context).accent;

  static Color edge(BuildContext context) => civicColors(context).border;

  /// A headline: the app's serif, large enough to lead, never so large that
  /// a long headline becomes the whole page.
  static TextStyle headline(
    BuildContext context, {
    double size = 30,
    Color? color,
  }) => GoogleFonts.lora(
    color: color ?? ink(context),
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: 1.16,
    letterSpacing: -0.4,
  );

  /// The short summary under a headline — the "insight" itself.
  static TextStyle standfirst(BuildContext context, {Color? color}) =>
      GoogleFonts.inter(
        color: color ?? soft(context),
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 1.55,
      );

  /// Long-form reading text.
  static TextStyle body(
    BuildContext context, {
    double size = bodySize,
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => GoogleFonts.inter(
    color: color ?? ink(context),
    fontSize: size,
    fontWeight: weight,
    height: bodyHeight,
  );

  /// Section names and other small, scannable labels.
  static TextStyle label(BuildContext context, {Color? color}) =>
      GoogleFonts.inter(
        color: color ?? accent(context),
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        height: 1.3,
        letterSpacing: 1.1,
      );

  /// Dates, sources and other attribution.
  static TextStyle meta(BuildContext context, {Color? color}) =>
      GoogleFonts.inter(
        color: color ?? soft(context),
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 1.45,
      );
}

/// One insight card: a quiet surface, a hairline edge and a soft shadow in
/// the light theme only, where a shadow on navy would just look like dirt.
class PulseInsightCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const PulseInsightCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(PulseInsight.cardPadding),
    this.onTap,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(PulseInsight.cardRadius);
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PulseInsight.cardColor(context),
        borderRadius: radius,
        border: Border.all(color: PulseInsight.edge(context)),
        boxShadow: PulseInsight.isDark(context)
            ? null
            : const [
                BoxShadow(
                  color: Color(0x140B2233),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
    if (semanticLabel == null) return card;
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: ExcludeSemantics(child: card),
    );
  }
}

/// A small pill for a category, a status or a date. Text is allowed to grow;
/// the pill grows with it instead of clipping it.
class PulseInsightChip extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? color;

  const PulseInsightChip({
    super.key,
    required this.text,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? PulseInsight.accent(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint.withValues(
          alpha: PulseInsight.isDark(context) ? 0.16 : 0.1,
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tint.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: tint),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              style: GoogleFonts.inter(
                color: tint,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A section heading with the accent rule the rest of Civix uses, set at a
/// size a reader can scan while scrolling.
class PulseInsightHeading extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const PulseInsightHeading({super.key, required this.text, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: PulseInsight.accent(context),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: GoogleFonts.lora(
                color: PulseInsight.ink(context),
                fontSize: 21,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A photograph in the insight shape, with its caption and credit kept
/// together underneath rather than floating over the picture.
class PulseInsightPhoto extends StatelessWidget {
  final Widget photo;
  final String? caption;
  final double aspectRatio;

  const PulseInsightPhoto({
    super.key,
    required this.photo,
    this.caption,
    this.aspectRatio = PulseInsight.photoAspect,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(PulseInsight.photoRadius),
        child: AspectRatio(aspectRatio: aspectRatio, child: photo),
      ),
      if (caption != null && caption!.trim().isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(caption!.trim(), style: PulseInsight.meta(context)),
      ],
    ],
  );
}
