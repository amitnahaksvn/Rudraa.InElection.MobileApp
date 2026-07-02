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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(schemeCategoryIcon(scheme.category), color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(scheme.category,
                            style: AppTypography.mono(accent, size: 9.5)),
                      ),
                      if (scheme.stateName != null) ...[
                        const SizedBox(width: 6),
                        Text(scheme.stateName!,
                            style: AppTypography.caption(colors.inkFaint)
                                .copyWith(fontSize: 11)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(scheme.displayName,
                      style: AppTypography.bodyMed(colors.ink, size: 14.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  if (scheme.benefits.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(scheme.benefits.first,
                        style: AppTypography.caption(colors.inkSoft),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.inkFaint, size: 20),
          ],
        ),
      ),
    );
  }
}
