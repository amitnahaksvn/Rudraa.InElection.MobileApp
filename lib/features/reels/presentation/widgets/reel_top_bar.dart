import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';

/// The feed header, floating over the article.
///
/// Transparent by design. When an article is behind it ([overPhoto]) the article
/// paints its own top scrim and everything here is drawn in white, so contrast
/// comes from that scrim rather than the app theme — theme-coloured text over an
/// arbitrary news photo is what made this row hard to read before. On screens with
/// no imagery behind the header (the Following tab, an empty feed) there is no
/// scrim to read against, so it falls back to theme colours.
class ReelTopBar extends StatelessWidget {
  final bool isDark;
  final AppColorScheme colors;

  /// Whether an article's imagery (and its scrim) is behind the header.
  final bool overPhoto;

  /// 0 = For You, 1 = Following.
  final int activeTab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onSearchTap;

  const ReelTopBar({
    super.key,
    required this.isDark,
    required this.colors,
    required this.overPhoto,
    required this.activeTab,
    required this.onTabChanged,
    required this.onSearchTap,
  });

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    final fg = overPhoto ? Colors.white : colors.ink;
    final fgMuted = overPhoto
        ? Colors.white.withValues(alpha: 0.62)
        : colors.ink.withValues(alpha: 0.45);

    return Padding(
      padding: EdgeInsets.only(top: topPad + 6, bottom: 4, left: 18, right: 8),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: Color(0xFF2BB6B0),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: Color(0x992BB6B0), blurRadius: 10),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text('InElection', style: AppTypography.headline(fg, size: 16)),

          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Tab(
                  label: 'Following',
                  selected: activeTab == 1,
                  fg: fg,
                  fgMuted: fgMuted,
                  onTap: () => onTabChanged(1),
                ),
                const SizedBox(width: 18),
                _Tab(
                  label: 'For You',
                  selected: activeTab == 0,
                  fg: fg,
                  fgMuted: fgMuted,
                  onTap: () => onTabChanged(0),
                ),
              ],
            ),
          ),

          _IconButton(
            icon: isDark ? Icons.wb_sunny_outlined : Icons.nightlight_round,
            tooltip: isDark ? 'Light mode' : 'Dark mode',
            color: fg,
            onTap: () => context.read<ReelBloc>().add(const ReelThemeToggled()),
          ),
          _IconButton(
            icon: Icons.search,
            tooltip: 'Search the feed',
            color: fg,
            onTap: onSearchTap,
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final bool selected;
  final Color fg;
  final Color fgMuted;
  final VoidCallback onTap;

  const _Tab({
    required this.label,
    required this.selected,
    required this.fg,
    required this.fgMuted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.bodyMed(selected ? fg : fgMuted, size: 14),
            ),
            const SizedBox(height: 3),
            Container(
              height: 2.5,
              width: 44,
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF2BB6B0) : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  const _IconButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: color, size: 21),
        ),
      ),
    );
  }
}
