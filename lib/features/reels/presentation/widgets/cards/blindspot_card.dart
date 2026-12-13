import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/entities/reel_card.dart';
import '../../bloc/reel_bloc.dart';
import '../../bloc/reel_event.dart';
import '../../bloc/reel_state.dart';
import '../shared/frontline_background.dart';
import '../shared/leaning_bar.dart';
import '../shared/topic_eyebrow.dart';

class BlindspotCardWidget extends StatelessWidget {
  final BlindspotCard card;
  final AppColorScheme colors;
  final bool isDark;
  final bool isActive;

  const BlindspotCardWidget({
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
          child: _BlindspotContent(
            card: card,
            colors: colors,
            isActive: isActive,
          ),
        ),
      ],
    );
  }
}

class _BlindspotContent extends StatelessWidget {
  final BlindspotCard card;
  final AppColorScheme colors;
  final bool isActive;

  const _BlindspotContent({
    required this.card,
    required this.colors,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (prev, curr) =>
          prev.isRevealed(card.id) != curr.isRevealed(card.id),
      builder: (context, state) {
        final revealed = state.isRevealed(card.id);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Eye-slash icon box
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: colors.falseColor.withValues(alpha: 0.16),
              ),
              child: Icon(
                Icons.visibility_off_outlined,
                color: colors.falseColor,
                size: 26,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'YOUR BLINDSPOT',
              style: AppTypography.monoLabel(colors.falseColor, size: 11),
            ),
            const SizedBox(height: 8),
            Text(
              card.blindMessage,
              style: AppTypography.headline(colors.ink, size: 24),
            ),
            const SizedBox(height: 6),
            Text(
              'On: ${card.headline}',
              style: AppTypography.caption(colors.ink.withValues(alpha: 0.6)),
            ),
            const SizedBox(height: 12),
            LeaningBar(
              leaning: card.leaning,
              colors: colors,
              animate: isActive,
            ),
            const SizedBox(height: 12),
            if (!revealed)
              GestureDetector(
                onTap: () =>
                    context.read<ReelBloc>().add(ReelRevealToggled(card.id)),
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "Show me the ${card.missingLean}'s coverage",
                        style: AppTypography.bodyMed(
                          colors.onAccent,
                          size: 14.5,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Icon(
                        Icons.arrow_forward,
                        color: colors.onAccent,
                        size: 17,
                      ),
                    ],
                  ),
                ),
              )
            else
              AnimatedOpacity(
                duration: const Duration(milliseconds: 340),
                opacity: revealed ? 1 : 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: card.otherFrames.map((o) {
                    final sideColor = colors.right;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: colors.ink.withValues(alpha: 0.05),
                        border: Border.all(
                          color: sideColor.withValues(alpha: 0.32),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: sideColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                '${o.outlet} · Right',
                                style: AppTypography.mono(sideColor, size: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Text(
                            '"${o.frame}"',
                            style: AppTypography.body(colors.ink, size: 14.5),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}
