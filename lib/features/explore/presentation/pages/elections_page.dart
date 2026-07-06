import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../map/presentation/pages/political_map_page.dart';

/// Explore → Elections. Currently surfaces "General Elections" (the Lok Sabha
/// / assembly political map, state-aggregate). Room to grow to the full
/// 10-15 item elections menu without a new page — just more entries/sections
/// here.
class ElectionsPage extends StatelessWidget {
  const ElectionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Icon(Icons.arrow_back_ios_new, size: 18, color: colors.ink),
                  ),
                  const SizedBox(width: 14),
                  Text('Elections', style: AppTypography.headline(colors.ink, size: 24)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('GENERAL ELECTIONS',
                  style: AppTypography.monoLabel(colors.inkFaint, size: 11)),
            ),
            const SizedBox(height: 10),
            _ElectionItemCard(
              title: 'Political Map',
              subtitle: 'States coloured by the party in government',
              icon: Icons.map_outlined,
              color: colors.accent,
              colors: colors,
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PoliticalMapPage())),
            ),
          ],
        ),
      ),
    );
  }
}

class _ElectionItemCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _ElectionItemCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 27),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTypography.headline(colors.ink, size: 17)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: AppTypography.caption(colors.inkSoft)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.inkFaint, size: 22),
          ],
        ),
      ),
    );
  }
}
