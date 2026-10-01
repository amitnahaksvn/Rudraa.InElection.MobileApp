import 'package:flutter/material.dart';
import '../../../../core/widgets/source_link.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/scheme.dart';

class SchemeDetailPage extends StatelessWidget {
  final Scheme scheme;
  const SchemeDetailPage({super.key, required this.scheme});

  Color _categoryColor(AppColorScheme colors) {
    switch (scheme.category) {
      case 'Health':
        return colors.falseColor;
      case 'Agriculture':
        return colors.verified;
      case 'Housing':
        return colors.disputed;
      case 'Women & Child':
        return colors.ai;
      case 'Employment':
        return colors.info;
      case 'Education':
        return const Color(0xFF7C5CFC);
      case 'Finance':
        return colors.accent;
      default:
        return colors.accent;
    }
  }

  Future<void> _apply(BuildContext context) async {
    if (scheme.applyUrl != null) {
      await openCivicSource(context, scheme.applyUrl!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final l = context.l10n;
    final accent = _categoryColor(colors);

    return Scaffold(
      backgroundColor: colors.page,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.of(context).padding.top + 10,
                16,
                22,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [accent.withValues(alpha: 0.16), colors.bg],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: colors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.border),
                          ),
                          child: Icon(
                            Icons.arrow_back_ios_new,
                            size: 14,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _Tag(
                        text: scheme.level == 'state'
                            ? (scheme.stateName ?? l.t('schemes.state'))
                            : l.t('schemes.national'),
                        color: accent,
                        colors: colors,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      scheme.category,
                      style: AppTypography.bodyMed(accent, size: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    scheme.name,
                    style: AppTypography.headline(colors.ink, size: 22),
                  ),
                  if (scheme.department != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      scheme.department!,
                      style: AppTypography.caption(colors.inkSoft),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (scheme.launchYear != null) ...[
                    Text(
                      'Launched in ${scheme.launchYear}',
                      style: AppTypography.bodyMed(colors.accent),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (scheme.applyUrl == null ||
                      scheme.applyUrl!.trim().isEmpty) ...[
                    const CivicNote(
                      'An application link is not recorded. Follow the application instructions below or contact the administering department.',
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (scheme.description != null) ...[
                    Text(
                      scheme.description!,
                      style: AppTypography.body(colors.inkSoft, size: 14),
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (scheme.benefits.isNotEmpty)
                    _ListCard(
                      title: l.t('schemes.benefits'),
                      icon: Icons.card_giftcard,
                      items: scheme.benefits,
                      accent: accent,
                      colors: colors,
                      bullet: _Bullet.check,
                    ),
                  if (scheme.eligibilityCriteria.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _ListCard(
                      title: l.t('schemes.eligibilityCriteria'),
                      icon: Icons.checklist_rtl,
                      subtitle: scheme.eligibilitySummary,
                      items: scheme.eligibilityCriteria,
                      accent: accent,
                      colors: colors,
                      bullet: _Bullet.dot,
                    ),
                  ],
                  if (scheme.documentsRequired.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _ListCard(
                      title: l.t('schemes.documents'),
                      icon: Icons.description_outlined,
                      items: scheme.documentsRequired,
                      accent: accent,
                      colors: colors,
                      bullet: _Bullet.doc,
                    ),
                  ],
                  if (scheme.howToApply != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.how_to_reg_outlined,
                                size: 18,
                                color: accent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                l.t('schemes.apply'),
                                style: AppTypography.bodyMed(
                                  colors.ink,
                                  size: 15,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            scheme.howToApply!,
                            style: AppTypography.body(
                              colors.inkSoft,
                              size: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar:
          scheme.applyUrl != null && scheme.applyUrl!.isNotEmpty
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: GestureDetector(
                  onTap: () => _apply(context),
                  child: Container(
                    height: 54,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.open_in_new,
                          size: 18,
                          color: colors.onAccent,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          l.t('schemes.applyOnline'),
                          style: AppTypography.bodyMed(
                            colors.onAccent,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

enum _Bullet { check, dot, doc }

class _ListCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  final List<String> items;
  final Color accent;
  final AppColorScheme colors;
  final _Bullet bullet;

  const _ListCard({
    required this.title,
    required this.icon,
    this.subtitle,
    required this.items,
    required this.accent,
    required this.colors,
    required this.bullet,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Text(title, style: AppTypography.bodyMed(colors.ink, size: 15)),
            ],
          ),
          if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: AppTypography.body(colors.inkSoft, size: 13),
            ),
          ],
          const SizedBox(height: 12),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _leading(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item,
                      style: AppTypography.body(colors.ink, size: 13.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _leading() {
    switch (bullet) {
      case _Bullet.check:
        return Icon(Icons.check_circle, size: 17, color: accent);
      case _Bullet.doc:
        return Icon(
          Icons.insert_drive_file_outlined,
          size: 16,
          color: colors.inkFaint,
        );
      case _Bullet.dot:
        return Container(
          margin: const EdgeInsets.only(top: 6),
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        );
    }
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  final AppColorScheme colors;
  const _Tag({required this.text, required this.color, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(text, style: AppTypography.bodyMed(color, size: 12)),
    );
  }
}
