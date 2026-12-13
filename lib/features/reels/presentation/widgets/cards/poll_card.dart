import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/entities/reel_card.dart';
import '../../../domain/entities/leaning_data.dart';
import '../../bloc/reel_bloc.dart';
import '../../bloc/reel_event.dart';
import '../../bloc/reel_state.dart';
import '../shared/frontline_background.dart';
import '../shared/topic_eyebrow.dart';

class PollCardWidget extends StatelessWidget {
  final PollCard card;
  final AppColorScheme colors;
  final bool isDark;
  final bool isActive;

  const PollCardWidget({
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
          child: _PollContent(card: card, colors: colors, isActive: isActive),
        ),
      ],
    );
  }
}

class _PollContent extends StatelessWidget {
  final PollCard card;
  final AppColorScheme colors;
  final bool isActive;

  const _PollContent({
    required this.card,
    required this.colors,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (prev, curr) => prev.voteFor(card.id) != curr.voteFor(card.id),
      builder: (context, state) {
        final vote = state.voteFor(card.id);
        final voted = vote != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Live poll label
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'LIVE POLL',
                  style: AppTypography.monoLabel(colors.accent, size: 10.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              card.headline,
              style: AppTypography.headline(colors.ink, size: 25),
            ),
            const SizedBox(height: 10),
            Text(
              card.prompt,
              style: AppTypography.body(
                colors.ink.withValues(alpha: 0.8),
                size: 15.5,
              ),
            ),
            const SizedBox(height: 16),
            if (!voted) ...[
              _PollOptions(card: card, colors: colors),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Tap to lock your guess — then see the truth',
                  style: AppTypography.mono(
                    colors.ink.withValues(alpha: 0.45),
                    size: 11,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ] else ...[
              _PollResult(
                card: card,
                vote: vote,
                colors: colors,
                isActive: isActive,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PollOptions extends StatelessWidget {
  final PollCard card;
  final AppColorScheme colors;

  const _PollOptions({required this.card, required this.colors});

  @override
  Widget build(BuildContext context) {
    final options = [
      ('Left', 'left', colors.left),
      ('Centre', 'center', colors.center),
      ('Right', 'right', colors.right),
    ];

    return Row(
      children: options.map((o) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: o.$2 == 'right' ? 0 : 10),
            child: GestureDetector(
              onTap: () =>
                  context.read<ReelBloc>().add(ReelPollVoted(card.id, o.$2)),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  border: Border.all(color: o.$3.withValues(alpha: 0.6)),
                  borderRadius: BorderRadius.circular(14),
                  color: colors.ink.withValues(alpha: 0.06),
                ),
                alignment: Alignment.center,
                child: Text(
                  o.$1,
                  style: AppTypography.bodyMed(colors.ink, size: 15),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _PollResult extends StatelessWidget {
  final PollCard card;
  final String vote;
  final AppColorScheme colors;
  final bool isActive;

  const _PollResult({
    required this.card,
    required this.vote,
    required this.colors,
    required this.isActive,
  });

  String _guessLabel() {
    switch (vote) {
      case 'left':
        return 'Left';
      case 'center':
        return 'Centre';
      case 'right':
        return 'Right';
      default:
        return '';
    }
  }

  String _domLabel(LeaningData l) => l.dominantLabel.toLowerCase();

  @override
  Widget build(BuildContext context) {
    final guessLabel = _guessLabel();
    final domColor = colors.leaningColor(card.leaning.dominantLean);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 360),
      opacity: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Result bar
          SizedBox(
            height: 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Row(
                children: [
                  Expanded(
                    flex: card.leaning.left,
                    child: Container(color: colors.left),
                  ),
                  Expanded(
                    flex: card.leaning.center,
                    child: Container(color: colors.center),
                  ),
                  Expanded(
                    flex: card.leaning.right,
                    child: Container(color: colors.right),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          RichText(
            text: TextSpan(
              style: AppTypography.body(colors.ink, size: 15),
              children: [
                const TextSpan(text: 'You guessed '),
                TextSpan(
                  text: guessLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: '. Coverage actually '),
                TextSpan(
                  text: _domLabel(card.leaning),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: domColor,
                  ),
                ),
                TextSpan(
                  text:
                      ' — ${card.leaning.right}% of ${card.leaning.sources} outlets leaned right.',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Most readers under-rate the tilt. That gap is the story.',
            style: AppTypography.mono(
              colors.ink.withValues(alpha: 0.45),
              size: 11,
            ),
          ),
        ],
      ),
    );
  }
}
