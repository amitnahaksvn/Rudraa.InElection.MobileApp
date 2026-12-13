import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/leaning_data.dart';
import '../../domain/entities/reel_card.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';
import '../bloc/reel_state.dart';
import '../../../../core/utils/keyboard.dart';

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final _controller = TextEditingController();
  String _topic = 'General';
  String _lean = 'center';
  static const _maxChars = 280;

  static const _topics = [
    'General',
    'Election Commission',
    'Infrastructure',
    'Agriculture',
    'Technology',
    'Economy',
    'Foreign Policy',
    'Pulse',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final leaningData = switch (_lean) {
      'left' => const LeaningData(left: 75, center: 20, right: 5, sources: 1),
      'right' => const LeaningData(left: 5, center: 20, right: 75, sources: 1),
      _ => const LeaningData(left: 20, center: 60, right: 20, sources: 1),
    };

    final headline = text.length > 80 ? '${text.substring(0, 77)}…' : text;

    final card = HookCard(
      id: 'post_${DateTime.now().millisecondsSinceEpoch}',
      topic: _topic,
      factCheck: FactCheck.none,
      readers: 1,
      likes: 0,
      comments: 0,
      shares: 0,
      leaning: leaningData,
      outlets: const [],
      headline: headline,
      hook: text,
      reveal: 'Your take — posted just now.',
    );

    context.read<ReelBloc>().add(ReelPostAdded(card));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      builder: (context, state) {
        final colors = civicColors(context);
        final remaining = _maxChars - _controller.text.length;
        final canPost = _controller.text.trim().isNotEmpty && remaining >= 0;

        return Scaffold(
          backgroundColor: colors.page,
          appBar: AppBar(
            backgroundColor: colors.page,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            automaticallyImplyLeading: false,
            leadingWidth: 90,
            leading: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: colors.inkSoft),
              child: Text(
                'Cancel',
                style: AppTypography.bodyMed(colors.inkSoft),
              ),
            ),
            title: Text('New Post', style: AppTypography.bodyMed(colors.ink)),
            centerTitle: true,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
                child: FilledButton(
                  onPressed: canPost ? () => _submit(context) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    disabledBackgroundColor: colors.accent.withValues(
                      alpha: 0.35,
                    ),
                    disabledForegroundColor: colors.onAccent.withValues(
                      alpha: 0.6,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 0,
                    minimumSize: const Size(0, 36),
                  ),
                  child: Text(
                    'Post',
                    style: AppTypography.bodyMed(colors.onAccent),
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Divider(height: 1, color: colors.border),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: colors.accentSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.person,
                              color: colors.accent,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              onTapOutside: dismissKeyboard,
                              controller: _controller,
                              maxLines: null,
                              minLines: 6,
                              autofocus: true,
                              style: AppTypography.body(colors.ink, size: 17),
                              decoration: InputDecoration(
                                hintText: "What's your take on this?",
                                hintStyle: AppTypography.body(
                                  colors.inkFaint,
                                  size: 17,
                                ),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Divider(color: colors.border),
                      const SizedBox(height: 16),
                      _Label(label: 'Topic', colors: colors),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _topics.map((t) {
                          final sel = t == _topic;
                          return GestureDetector(
                            onTap: () => setState(() => _topic = t),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: sel
                                    ? colors.accent.withValues(alpha: 0.1)
                                    : colors.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: sel ? colors.accent : colors.border,
                                  width: sel ? 1.5 : 1,
                                ),
                              ),
                              child: Text(
                                t,
                                style:
                                    AppTypography.caption(
                                      sel ? colors.accent : colors.inkSoft,
                                    ).copyWith(
                                      fontWeight: sel
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      _Label(label: 'Your Lean', colors: colors),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _LeanChip(
                            label: 'Left',
                            value: 'left',
                            selected: _lean,
                            activeColor: colors.left,
                            colors: colors,
                            onTap: () => setState(() => _lean = 'left'),
                          ),
                          const SizedBox(width: 8),
                          _LeanChip(
                            label: 'Center',
                            value: 'center',
                            selected: _lean,
                            activeColor: colors.center,
                            colors: colors,
                            onTap: () => setState(() => _lean = 'center'),
                          ),
                          const SizedBox(width: 8),
                          _LeanChip(
                            label: 'Right',
                            value: 'right',
                            selected: _lean,
                            activeColor: colors.right,
                            colors: colors,
                            onTap: () => setState(() => _lean = 'right'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.of(context).padding.bottom + 8,
                ),
                decoration: BoxDecoration(
                  color: colors.bg,
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (remaining <= 60)
                      _CharCounter(remaining: remaining, colors: colors),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Label extends StatelessWidget {
  final String label;
  final AppColorScheme colors;
  const _Label({required this.label, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: AppTypography.monoLabel(
        colors.inkFaint,
        size: 10,
      ).copyWith(letterSpacing: 0.8),
    );
  }
}

class _LeanChip extends StatelessWidget {
  final String label;
  final String value;
  final String selected;
  final Color activeColor;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _LeanChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.activeColor,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sel = value == selected;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: sel ? activeColor.withValues(alpha: 0.1) : colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: sel ? activeColor : colors.border,
            width: sel ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.bodyMed(
            sel ? activeColor : colors.inkSoft,
            size: 14,
          ),
        ),
      ),
    );
  }
}

class _CharCounter extends StatelessWidget {
  final int remaining;
  final AppColorScheme colors;
  const _CharCounter({required this.remaining, required this.colors});

  @override
  Widget build(BuildContext context) {
    final color = remaining < 0
        ? colors.falseColor
        : remaining < 20
        ? colors.disputed
        : colors.inkFaint;

    return Row(
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            value: (280 - remaining.clamp(0, 280)) / 280,
            strokeWidth: 2.5,
            backgroundColor: colors.border,
            valueColor: AlwaysStoppedAnimation<Color>(
              remaining < 0 ? colors.falseColor : colors.accent,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text('$remaining', style: AppTypography.mono(color, size: 12)),
      ],
    );
  }
}
