import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/entities/reel_card.dart';

class TopicEyebrow extends StatefulWidget {
  final ReelCard card;
  final AppColorScheme colors;

  const TopicEyebrow({super.key, required this.card, required this.colors});

  @override
  State<TopicEyebrow> createState() => _TopicEyebrowState();
}

class _TopicEyebrowState extends State<TopicEyebrow>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Color _accentColor() {
    return widget.colors.accent;
  }

  String _fmLabel() {
    switch (widget.card.factCheck) {
      case FactCheck.verified:
        return '✓ Verified';
      case FactCheck.disputed:
        return '⚠ Disputed';
      case FactCheck.falseInfo:
        return '✕ False';
      case FactCheck.none:
        return '';
    }
  }

  Color _fmColor() {
    switch (widget.card.factCheck) {
      case FactCheck.verified:
        return widget.colors.verified;
      case FactCheck.disputed:
        return widget.colors.disputed;
      case FactCheck.falseInfo:
        return widget.colors.falseColor;
      case FactCheck.none:
        return Colors.transparent;
    }
  }

  String _fmtK(int n) => n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}k' : '$n';

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor();
    return Row(
      children: [
        Flexible(
          child: _TopicChip(
            label: widget.card.topic,
            accent: accent,
            colors: widget.colors,
          ),
        ),
        const SizedBox(width: 8),
        AnimatedBuilder(
          animation: _pulse,
          builder: (_, _) => Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: widget.colors.falseColor,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          '${_fmtK(widget.card.readers)} reading now',
          style: AppTypography.mono(
            widget.colors.ink.withValues(alpha: 0.72),
            size: 11,
          ),
        ),
        const Spacer(),
        if (widget.card.factCheck != FactCheck.none)
          Text(_fmLabel(), style: AppTypography.bodyMed(_fmColor(), size: 11)),
      ],
    );
  }
}

class _TopicChip extends StatelessWidget {
  final String label;
  final Color accent;
  final AppColorScheme colors;

  const _TopicChip({
    required this.label,
    required this.accent,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: accent.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(999),
        color: accent.withValues(alpha: 0.1),
      ),
      child: Text(
        label.toUpperCase(),
        style: AppTypography.monoLabel(accent, size: 10),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}
