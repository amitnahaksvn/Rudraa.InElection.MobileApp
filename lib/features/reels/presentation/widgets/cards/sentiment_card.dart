import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/entities/reel_card.dart';
import '../../bloc/reel_bloc.dart';
import '../../bloc/reel_event.dart';
import '../../bloc/reel_state.dart';
import '../shared/frontline_background.dart';
import '../shared/topic_eyebrow.dart';

class SentimentCardWidget extends StatelessWidget {
  final SentimentCard card;
  final AppColorScheme colors;
  final bool isDark;
  final bool isActive;

  const SentimentCardWidget({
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
          child: _SentimentContent(
            card: card,
            colors: colors,
            isActive: isActive,
          ),
        ),
      ],
    );
  }
}

class _SentimentContent extends StatelessWidget {
  final SentimentCard card;
  final AppColorScheme colors;
  final bool isActive;

  const _SentimentContent({
    required this.card,
    required this.colors,
    required this.isActive,
  });

  static const List<String> _emojis = ['😣', '😕', '😐', '🙂', '😄'];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (prev, curr) =>
          prev.reactFor(card.id) != curr.reactFor(card.id),
      builder: (context, state) {
        final myReact = state.reactFor(card.id);
        final hasReact = myReact != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Person header
            Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFC8602E), Color(0xFF3CCBDD)],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    card.personInitials,
                    style: AppTypography.headline(Colors.white, size: 18),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.personName,
                      style: AppTypography.headline(colors.ink, size: 21),
                    ),
                    Text(
                      card.personRole,
                      style: AppTypography.mono(
                        colors.ink.withValues(alpha: 0.55),
                        size: 11.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              card.prompt,
              style: AppTypography.body(
                colors.ink.withValues(alpha: 0.85),
                size: 15.5,
              ),
            ),
            const SizedBox(height: 12),
            // Emoji reactions
            Row(
              children: List.generate(_emojis.length, (k) {
                final selected = myReact == k;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: k < 4 ? 8 : 0),
                    child: GestureDetector(
                      onTap: () => context.read<ReelBloc>().add(
                        ReelSentimentReacted(card.id, k),
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: 54,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? colors.accent
                                : colors.ink.withValues(alpha: 0.12),
                            width: 1.5,
                          ),
                          color: selected
                              ? colors.accent.withValues(alpha: 0.2)
                              : colors.ink.withValues(alpha: 0.05),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _emojis[k],
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            if (hasReact) ...[
              const SizedBox(height: 8),
              Text(
                '✓ Your read is in — added to the public pulse.',
                style: AppTypography.mono(colors.accent, size: 11),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'PUBLIC FEEDBACK THIS WEEK',
              style: AppTypography.monoLabel(
                colors.ink.withValues(alpha: 0.45),
                size: 10.5,
              ),
            ),
            const SizedBox(height: 8),
            _SentimentBar(card: card, colors: colors, isActive: isActive),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'Positive ${card.positive}',
                  style: AppTypography.data(colors.verified, size: 12),
                ),
                const SizedBox(width: 14),
                Text(
                  'Neutral ${card.neutral}',
                  style: AppTypography.data(
                    colors.ink.withValues(alpha: 0.7),
                    size: 12,
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  'Negative ${card.negative}',
                  style: AppTypography.data(colors.falseColor, size: 12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _SparkLine(data: card.sparkData, colors: colors),
            const SizedBox(height: 8),
            Text(
              card.driver,
              style: AppTypography.caption(colors.ink.withValues(alpha: 0.6)),
            ),
          ],
        );
      },
    );
  }
}

class _SentimentBar extends StatefulWidget {
  final SentimentCard card;
  final AppColorScheme colors;
  final bool isActive;

  const _SentimentBar({
    required this.card,
    required this.colors,
    required this.isActive,
  });

  @override
  State<_SentimentBar> createState() => _SentimentBarState();
}

class _SentimentBarState extends State<_SentimentBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    if (widget.isActive) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _ctrl.forward();
      });
    } else {
      _ctrl.value = 1;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) {
        final t = _anim.value;
        final pos = (widget.card.positive * t).round();
        final neu = (widget.card.neutral * t).round();
        final neg = (widget.card.negative * t).round();
        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                Expanded(
                  flex: pos,
                  child: Container(color: widget.colors.verified),
                ),
                Expanded(
                  flex: neu,
                  child: Container(color: widget.colors.center),
                ),
                Expanded(
                  flex: neg.clamp(1, 100),
                  child: Container(color: widget.colors.falseColor),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SparkLine extends StatelessWidget {
  final List<double> data;
  final AppColorScheme colors;

  const _SparkLine({required this.data, required this.colors});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: CustomPaint(
        painter: _SparkLinePainter(data: data, color: colors.accent),
        size: const Size(double.infinity, 46),
      ),
    );
  }
}

class _SparkLinePainter extends CustomPainter {
  final List<double> data;
  final Color color;

  _SparkLinePainter({required this.data, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final minV = data.reduce((a, b) => a < b ? a : b);
    final maxV = data.reduce((a, b) => a > b ? a : b);
    final range = (maxV - minV).clamp(1.0, double.infinity);

    final path = Path();
    for (int i = 0; i < data.length; i++) {
      final x = i * size.width / (data.length - 1);
      final y = size.height - ((data[i] - minV) / range) * size.height * 0.85;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparkLinePainter old) =>
      old.data != data || old.color != color;
}
