import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../features/explore/presentation/pages/explore_page.dart';
import '../../../../features/map/presentation/pages/political_map_page.dart';
import '../../../../features/settings/presentation/pages/you_page.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';
import '../bloc/reel_state.dart';
import '../pages/create_post_page.dart';

class ReelBottomNav extends StatelessWidget {
  final AppColorScheme colors;

  const ReelBottomNav({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      buildWhen: (prev, curr) => prev.activeNavTab != curr.activeNavTab,
      builder: (context, state) {
        return Container(
          height: 64 + MediaQuery.of(context).padding.bottom,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                colors.bg.withValues(alpha: 0),
                colors.bg.withValues(alpha: 0.92),
              ],
            ),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).padding.bottom + 6,
            left: 6,
            right: 6,
          ),
          child: Row(
            children: [
              _NavItem(
                icon: Icons.home_outlined,
                iconFilled: Icons.home,
                label: context.l10n.t('nav.home'),
                active: state.activeNavTab == 0,
                colors: colors,
                onTap: () => context
                    .read<ReelBloc>()
                    .add(const ReelBottomNavTapped(0)),
              ),
              _NavItem(
                icon: Icons.search,
                iconFilled: Icons.search,
                label: context.l10n.t('nav.explore'),
                active: state.activeNavTab == 1,
                colors: colors,
                onTap: () {
                  final reelBloc = context.read<ReelBloc>();
                  reelBloc.add(const ReelBottomNavTapped(1));
                  Navigator.of(context)
                      .push(MaterialPageRoute(
                          builder: (_) => const ExplorePage()))
                      .then((_) => reelBloc.add(const ReelBottomNavTapped(0)));
                },
              ),
              _ComposeButton(colors: colors),
              _NavItem(
                icon: Icons.map_outlined,
                iconFilled: Icons.map,
                label: context.l10n.t('nav.map'),
                active: state.activeNavTab == 3,
                colors: colors,
                onTap: () {
                  final reelBloc = context.read<ReelBloc>();
                  reelBloc.add(const ReelBottomNavTapped(3));
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) => const PoliticalMapPage(),
                        ),
                      )
                      .then((_) =>
                          reelBloc.add(const ReelBottomNavTapped(0)));
                },
              ),
              _NavItem(
                icon: Icons.person_outline,
                iconFilled: Icons.person,
                label: context.l10n.t('nav.you'),
                active: state.activeNavTab == 4,
                colors: colors,
                onTap: () {
                  final reelBloc = context.read<ReelBloc>();
                  reelBloc.add(const ReelBottomNavTapped(4));
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const YouPage()))
                      .then((_) => reelBloc.add(const ReelBottomNavTapped(0)));
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData iconFilled;
  final String label;
  final bool active;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.iconFilled,
    required this.label,
    required this.active,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? colors.ink : colors.ink.withValues(alpha: 0.5);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(active ? iconFilled : icon, color: color, size: 24),
            const SizedBox(height: 3),
            Text(label,
                style: AppTypography.caption(color).copyWith(fontSize: 9.5)),
          ],
        ),
      ),
    );
  }
}

class _ComposeButton extends StatelessWidget {
  final AppColorScheme colors;

  const _ComposeButton({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          final reelBloc = context.read<ReelBloc>();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BlocProvider.value(
                value: reelBloc,
                child: const CreatePostPage(),
              ),
            ),
          );
        },
        child: Center(
          child: Container(
            width: 46,
            height: 46,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: colors.accent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: colors.accent.withValues(alpha: 0.5),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(Icons.add, color: colors.onAccent, size: 24),
          ),
        ),
      ),
    );
  }
}
