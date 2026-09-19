import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/scheme.dart';

/// Colour token for a scheme category — kept in one place so the list, detail
/// and eligibility screens agree.
Color schemeCategoryColor(String category, AppColorScheme colors) {
  switch (category) {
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

IconData schemeCategoryIcon(String category) {
  switch (category) {
    case 'Health':
      return Icons.local_hospital_outlined;
    case 'Agriculture':
      return Icons.agriculture_outlined;
    case 'Housing':
      return Icons.home_outlined;
    case 'Women & Child':
      return Icons.female_outlined;
    case 'Employment':
      return Icons.work_outline;
    case 'Education':
      return Icons.school_outlined;
    case 'Finance':
      return Icons.account_balance_outlined;
    case 'Utilities':
      return Icons.bolt_outlined;
    default:
      return Icons.volunteer_activism_outlined;
  }
}

class SchemeCard extends StatelessWidget {
  final Scheme scheme;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const SchemeCard({
    super.key,
    required this.scheme,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = schemeCategoryColor(scheme.category, colors);
    final benefit = scheme.benefits.isNotEmpty
        ? scheme.benefits.first
        : scheme.description;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      schemeCategoryIcon(scheme.category),
                      color: accent,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          scheme.category,
                          style: AppTypography.bodyMed(colors.ink, size: 13),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          scheme.stateName ??
                              (scheme.level == 'national'
                                  ? 'National scheme'
                                  : 'State scheme'),
                          style: AppTypography.caption(colors.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                scheme.name,
                style: AppTypography.headline(colors.ink, size: 18),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              if (scheme.shortName != null &&
                  scheme.shortName != scheme.name) ...[
                const SizedBox(height: 6),
                Text(
                  scheme.shortName!,
                  style: AppTypography.caption(colors.inkSoft),
                ),
              ],
              if (benefit != null && benefit.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  benefit,
                  style: AppTypography.body(colors.inkSoft, size: 13),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 16),
              Divider(height: 1, color: colors.border),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Benefits & eligibility',
                      style: AppTypography.bodyMed(colors.accent, size: 13),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: colors.accent,
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
