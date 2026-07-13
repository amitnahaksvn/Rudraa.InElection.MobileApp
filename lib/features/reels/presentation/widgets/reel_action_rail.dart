import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';
import '../bloc/reel_state.dart';
import '../../domain/entities/reel_card.dart';

class ReelActionRail extends StatelessWidget {
  final ReelCard card;
  final AppColorScheme colors;

  const ReelActionRail({super.key, required this.card, required this.colors});

  String _fmtK(int n) =>
      n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}k' : '$n';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (prev, curr) =>
          prev.isLiked(card.id) != curr.isLiked(card.id) ||
          prev.isSaved(card.id) != curr.isSaved(card.id),
      builder: (context, state) {
        final liked = state.isLiked(card.id);
        final saved = state.isSaved(card.id);
        // Derive the count from the card we were handed rather than looking it
        // up in `state.cards` — during rapid feed growth the outer build and
        // this inner builder can momentarily hold different states, and a
        // lookup for a card not in the other's list throws.
        final likeCount = card.likes + (liked ? 1 : 0);

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _RailButton(
              colors: colors,
              onTap: () =>
                  context.read<ReelBloc>().add(ReelLikeToggled(card.id)),
              icon: liked
                  ? Icons.favorite
                  : Icons.favorite_border,
              iconColor: liked ? colors.falseColor : colors.ink,
              label: _fmtK(likeCount),
            ),
            const SizedBox(height: 17),
            _RailButton(
              colors: colors,
              onTap: () {},
              icon: Icons.chat_bubble_outline,
              iconColor: colors.ink,
              label: _fmtK(card.comments),
            ),
            const SizedBox(height: 17),
            _RailButton(
              colors: colors,
              onTap: () {},
              icon: Icons.upload_outlined,
              iconColor: colors.ink,
              label: _fmtK(card.shares),
            ),
            const SizedBox(height: 17),
            _RailButton(
              colors: colors,
              onTap: () =>
                  context.read<ReelBloc>().add(ReelSaveToggled(card.id)),
              icon: saved ? Icons.bookmark : Icons.bookmark_border,
              iconColor: saved ? colors.accent : colors.ink,
              label: 'Save',
            ),
          ],
        );
      },
    );
  }
}

class _RailButton extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onTap;
  final IconData icon;
  final Color iconColor;
  final String label;

  const _RailButton({
    required this.colors,
    required this.onTap,
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.bg.withValues(alpha: 0.5),
            ),
            child: Icon(icon, color: iconColor, size: 25),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTypography.mono(colors.ink, size: 11),
          ),
        ],
      ),
    );
  }
}
