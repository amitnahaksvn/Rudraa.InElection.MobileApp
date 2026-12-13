import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/entities/reel_card.dart';
import '../shared/frontline_background.dart';
import '../shared/topic_eyebrow.dart';
import '../../../../../core/branding/app_brand.dart';

class SplitCardWidget extends StatelessWidget {
  final SplitCard card;
  final AppColorScheme colors;
  final bool isDark;
  final bool isActive;

  const SplitCardWidget({
    super.key,
    required this.card,
    required this.colors,
    required this.isDark,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Stack(
      children: [
        Positioned.fill(
          child: FrontlineBackground(
            topic: card.topic,
            isDark: isDark,
            colors: colors,
          ),
        ),
        Positioned(
          top: topInset + 62,
          left: 20,
          right: 20,
          child: TopicEyebrow(card: card, colors: colors),
        ),
        Positioned(
          left: 22,
          right: 74,
          bottom: 148 + bottomInset,
          child: _SplitContent(card: card, colors: colors),
        ),
      ],
    );
  }
}

class _SplitContent extends StatelessWidget {
  final SplitCard card;
  final AppColorScheme colors;

  const _SplitContent({required this.card, required this.colors});

  Color _sideColor(String side) {
    switch (side.toLowerCase()) {
      case 'left':
        return colors.left;
      case 'right':
        return colors.right;
      default:
        return colors.center;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'SAME STORY · THREE SIDES',
          style: AppTypography.monoLabel(colors.accent, size: 10.5),
        ),
        const SizedBox(height: 10),
        Text(
          card.headline,
          style: AppTypography.headline(colors.ink, size: 24),
        ),
        const SizedBox(height: 14),
        // Horizontal scroll of 3 perspective cards
        SizedBox(
          height: 165,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const PageScrollPhysics(),
            itemCount: card.sides.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final side = card.sides[i];
              final sideColor = _sideColor(side.side);
              return Container(
                width: 248,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: colors.ink.withValues(alpha: 0.05),
                  border: Border(
                    top: BorderSide(color: sideColor, width: 3),
                    left: BorderSide(color: colors.ink.withValues(alpha: 0.1)),
                    right: BorderSide(color: colors.ink.withValues(alpha: 0.1)),
                    bottom: BorderSide(
                      color: colors.ink.withValues(alpha: 0.1),
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: sideColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          side.side.toUpperCase(),
                          style: AppTypography.monoLabel(sideColor, size: 11),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      side.outlet,
                      style: AppTypography.mono(
                        colors.ink.withValues(alpha: 0.6),
                        size: 12,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '"${side.frame}"',
                      style: AppTypography.hook(
                        colors.ink,
                      ).copyWith(fontSize: 15.5, height: 1.39),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(
              Icons.arrow_forward,
              color: colors.ink.withValues(alpha: 0.5),
              size: 16,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Swipe — same facts, three framings. $kAppName never picks one.',
                style: AppTypography.mono(
                  colors.ink.withValues(alpha: 0.5),
                  size: 11,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
