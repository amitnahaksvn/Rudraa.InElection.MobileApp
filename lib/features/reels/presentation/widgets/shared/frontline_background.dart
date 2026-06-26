import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Photo-forward background for the Frontline skin.
/// Uses a topic-colored gradient as a photo placeholder, with a gradient
/// overlay that fades to near-opaque at the bottom so text is always legible.
class FrontlineBackground extends StatelessWidget {
  final String topic;
  final bool isDark;
  final AppColorScheme colors;

  const FrontlineBackground({
    super.key,
    required this.topic,
    required this.isDark,
    required this.colors,
  });

  LinearGradient _photoBg() {
    if (isDark) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1B2535), Color(0xFF0D131C), Color(0xFF070A0E)],
        stops: [0, 0.58, 1],
      );
    }
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFDFE5EC), Color(0xFFECEEF2), Color(0xFFF4F5F8)],
      stops: [0, 0.58, 1],
    );
  }

  LinearGradient _overlayGradient() {
    final bgColor = colors.bg;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        bgColor.withValues(alpha: 0.62),
        bgColor.withValues(alpha: 0.12),
        bgColor.withValues(alpha: 0.50),
        bgColor.withValues(alpha: 0.95),
      ],
      stops: const [0, 0.3, 0.6, 1],
    );
  }

  String _photoHint() {
    const hints = {
      'Infrastructure': 'Coastline · port',
      'Election Commission': 'Ballot · parliament',
      'Agriculture': 'Mandi · farmland',
      'Technology': 'Data centre',
      'Pulse': 'Portrait · A. Mehrotra',
    };
    return hints[topic] ?? 'Photo';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Photo placeholder gradient
        Container(
          decoration: BoxDecoration(gradient: _photoBg()),
        ),
        // Photo placeholder icon + label
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.image_outlined,
                size: 56,
                color: colors.ink.withValues(alpha: 0.16),
              ),
              const SizedBox(height: 12),
              Text(
                _photoHint().toUpperCase(),
                style: AppTypography.monoLabel(
                  colors.ink.withValues(alpha: 0.16),
                  size: 11,
                ),
              ),
            ],
          ),
        ),
        // Gradient overlay for text legibility
        Container(
          decoration: BoxDecoration(gradient: _overlayGradient()),
        ),
      ],
    );
  }
}
