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

class HookCardWidget extends StatelessWidget {
  final HookCard card;
  final AppColorScheme colors;
  final bool isDark;
  final bool isActive;

  const HookCardWidget({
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
        // Frontline photo background
        Positioned.fill(
          child: FrontlineBackground(
            topic: card.topic,
            isDark: isDark,
            colors: colors,
          ),
        ),
        // Eyebrow — positioned below the top bar
        Positioned(
          top: topInset + 62,
          left: 20,
          right: 20,
          child: TopicEyebrow(card: card, colors: colors),
        ),
        // Content pushed to bottom, above the bottom nav + home indicator
        Positioned(
          left: 22,
          right: 74,
          bottom: 148 + bottomInset,
          child: _HookContent(
            card: card,
            colors: colors,
            isActive: isActive,
          ),
        ),
      ],
    );
  }
}

class _HookContent extends StatelessWidget {
  final HookCard card;
  final AppColorScheme colors;
  final bool isActive;

  const _HookContent({
    required this.card,
    required this.colors,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (prev, curr) => prev.isRevealed(card.id) != curr.isRevealed(card.id),
      builder: (context, state) {
        final revealed = state.isRevealed(card.id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              card.headline,
              style: AppTypography.display(colors.ink),
            ),
            const SizedBox(height: 15),
            Text(
              card.hook,
              style: AppTypography.hook(colors.ink.withValues(alpha: 0.78)),
            ),
            const SizedBox(height: 15),
            // Leaning bar (Frontline skin uses bar, not needle/axis)
            LeaningBar(
              leaning: card.leaning,
              colors: colors,
              animate: isActive,
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                GestureDetector(
                  onTap: () => context
                      .read<ReelBloc>()
                      .add(ReelRevealToggled(card.id)),
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: colors.ink.withValues(alpha: 0.24)),
                      borderRadius: BorderRadius.circular(999),
                      color: colors.ink.withValues(alpha: 0.06),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      revealed ? 'Hide outlets' : 'See each outlet',
                      style: AppTypography.bodyMed(colors.ink, size: 11.5),
                    ),
                  ),
                ),
              ],
            ),
            if (revealed) ...[
              const SizedBox(height: 12),
              _OutletChips(card: card, colors: colors),
              const SizedBox(height: 9),
              Text(
                card.reveal,
                style: AppTypography.caption(colors.ink.withValues(alpha: 0.6)),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _OutletChips extends StatelessWidget {
  final HookCard card;
  final AppColorScheme colors;

  const _OutletChips({required this.card, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: card.outlets.map((o) {
        final chipColor = colors.leaningColor(o.leanLabel);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            border: Border.all(color: chipColor),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(color: chipColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                o.name,
                style: AppTypography.mono(
                    colors.ink.withValues(alpha: 0.82), size: 10.5),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
