import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

class ReelTopBar extends StatelessWidget {
  final bool isDark;
  final AppColorScheme colors;
  final bool overPhoto;
  final int activeTab;
  final ValueChanged<int> onTabChanged;
  final VoidCallback onSearchTap;
  static const double contentHeight = 88;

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
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.circle, color: Color(0xFF60E5D9), size: 12),
              const SizedBox(width: 8),
              Text(
                'InElection',
                style: AppTypography.headline(Colors.white, size: 20),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Search the feed',
                onPressed: onSearchTap,
                icon: const Icon(Icons.search, color: Colors.white, size: 26),
              ),
            ],
          ),
          InkWell(
            onTap: () => onTabChanged(0),
            child: Padding(
              padding: const EdgeInsets.only(top: 3, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'For you',
                    style: AppTypography.bodyMed(Colors.white, size: 13),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 44,
                    height: 2,
                    color: const Color(0xFF60E5D9),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
