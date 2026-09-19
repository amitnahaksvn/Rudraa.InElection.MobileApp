import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'civic_widgets.dart';

class ProfileTabs extends SliverPersistentHeaderDelegate {
  final TabBar tabs;
  ProfileTabs(this.tabs);
  @override
  double get minExtent => tabs.preferredSize.height;
  @override
  double get maxExtent => minExtent;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Material(color: civicColors(context).bg, child: tabs);
  @override
  bool shouldRebuild(covariant ProfileTabs oldDelegate) =>
      oldDelegate.tabs != tabs;
}

class ProfileTabBody extends StatelessWidget {
  final List<Widget> children;
  const ProfileTabBody({super.key, required this.children});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
    children: children,
  );
}

class ProfileFacts extends StatelessWidget {
  final Map<String, String> facts;
  const ProfileFacts({super.key, required this.facts});
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns =
              constraints.maxWidth < 270 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.2
              ? 1
              : 2;
          return Wrap(
            spacing: 20,
            runSpacing: 22,
            children: [
              for (final entry in facts.entries)
                SizedBox(
                  width: (constraints.maxWidth - 20 * (columns - 1)) / columns,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.value,
                        style: AppTypography.headline(c.ink, size: 20),
                      ),
                      const SizedBox(height: 6),
                      Text(entry.key, style: AppTypography.caption(c.inkSoft)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Facts stack when large text would leave the value squeezed into a column.
class ProfileField extends StatelessWidget {
  final String label, value;
  final AppColorScheme colors;
  final Color? valueColor;
  final bool dense;
  const ProfileField({
    super.key,
    required this.label,
    required this.value,
    required this.colors,
    this.valueColor,
    this.dense = false,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: dense ? 7 : 10),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final labelWidget = Text(
          label,
          style: AppTypography.body(colors.inkSoft, size: 13),
        );
        final valueWidget = Text(
          value,
          style: AppTypography.bodyMed(valueColor ?? colors.ink, size: 14),
        );
        if (constraints.maxWidth < 300 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.2) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [labelWidget, const SizedBox(height: 4), valueWidget],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: labelWidget),
            const SizedBox(width: 16),
            Expanded(flex: 3, child: valueWidget),
          ],
        );
      },
    ),
  );
}
