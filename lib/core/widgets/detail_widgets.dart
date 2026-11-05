import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../localization/app_localizations.dart';

/// A small library of building blocks shared by the candidate, person-profile
/// and finance detail screens, so those pages stay consistent with the party
/// page's card-based look (surface cards, borders, mono micro-labels).

/// A left-aligned section title with an optional trailing widget.
class SectionHeader extends StatelessWidget {
  final String title;
  final AppColorScheme colors;
  final Widget? trailing;
  const SectionHeader(this.title, this.colors, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr(title),
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      );
}

/// A rounded surface card with a hairline border.
class InfoCard extends StatelessWidget {
  final Widget child;
  final AppColorScheme colors;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? borderColor;
  const InfoCard({
    super.key,
    required this.child,
    required this.colors,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? colors.border),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Semantics(button: true, child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14), child: card));
  }
}

/// A compact headline metric — big value over a mono caption. Used in the stat
/// strips at the top of the candidate/donor/party-finance screens.
class StatTile extends StatelessWidget {
  final String value;
  final String label;
  final AppColorScheme colors;
  final Color? valueColor;
  final IconData? icon;
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    required this.colors,
    this.valueColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: valueColor ?? colors.ink),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: valueColor ?? colors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(label.toUpperCase(), style: AppTypography.monoLabel(colors.inkFaint, size: 9.5)),
        ],
      );
}

/// A horizontal strip of [StatTile]s separated by hairline dividers.
class StatStrip extends StatelessWidget {
  final List<StatTile> tiles;
  final AppColorScheme colors;
  const StatStrip({super.key, required this.tiles, required this.colors});

  @override
  Widget build(BuildContext context) => InfoCard(
        colors: colors,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              Expanded(child: tiles[i]),
              if (i < tiles.length - 1)
                Container(width: 1, height: 30, color: colors.border),
            ],
          ],
        ),
      );
}

/// A label → value row, with the value right-aligned and optionally selectable.
class KeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final AppColorScheme colors;
  final Color? valueColor;
  final bool dense;
  const KeyValueRow({
    super.key,
    required this.label,
    required this.value,
    required this.colors,
    this.valueColor,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: dense ? 5 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Text(label, style: AppTypography.body(colors.inkFaint, size: 13)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: AppTypography.bodyMed(valueColor ?? colors.ink, size: 13.5),
              ),
            ),
          ],
        ),
      );
}

/// A small pill/badge with a coloured tint.
class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, this.color, {super.key, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              text,
              style: GoogleFonts.robotoMono(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      );
}

/// A circular avatar that shows a network photo when present, else initials on
/// a tinted disc.
class Avatar extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final Color accent;
  final double size;
  const Avatar({
    super.key,
    required this.photoUrl,
    required this.name,
    required this.accent,
    this.size = 44,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length.clamp(0, 2)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final initials = Text(
      _initials,
      style: GoogleFonts.inter(
        fontSize: size * 0.34,
        fontWeight: FontWeight.w700,
        color: accent,
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: photoUrl != null && photoUrl!.trim().isNotEmpty
          ? CachedNetworkImage(
              imageUrl: photoUrl!,
              fit: BoxFit.cover,
              width: size,
              height: size,
              errorWidget: (_, _, _) => Center(child: initials),
            )
          : initials,
    );
  }
}

/// A centered empty-state block for sections/screens with no data yet.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final AppColorScheme colors;
  final String? sub;
  final EdgeInsetsGeometry padding;
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    required this.colors,
    this.sub,
    this.padding = const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 34, color: colors.inkFaint.withValues(alpha: 0.6)),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMed(colors.inkSoft, size: 14),
              ),
              if (sub != null) ...[
                const SizedBox(height: 6),
                Text(
                  sub!,
                  textAlign: TextAlign.center,
                  style: AppTypography.body(colors.inkFaint, size: 12.5),
                ),
              ],
            ],
          ),
        ),
      );
}

/// A simple sliver-free scaffold used by the detail screens: a back button,
/// title, and a scrolling body. Keeps the pages terse.
class DetailScaffold extends StatelessWidget {
  final String title;
  final AppColorScheme colors;
  final Color accent;
  final Widget body;
  final List<Widget>? actions;
  const DetailScaffold({
    super.key,
    required this.title,
    required this.colors,
    required this.accent,
    required this.body,
    this.actions,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: colors.page,
        appBar: AppBar(
          backgroundColor: colors.page,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          iconTheme: IconThemeData(color: colors.ink),
          title: Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: colors.ink,
            ),
          ),
          actions: actions,
        ),
        body: body,
      );
}
