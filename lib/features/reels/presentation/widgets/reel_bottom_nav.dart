import '../../../../core/storage/token_storage.dart';
import '../../../../core/theme/app_backdrop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../features/explore/presentation/pages/explore_page.dart';
import '../../../../features/map/presentation/pages/political_map_page.dart';
import '../../../../features/settings/presentation/pages/you_page.dart';
import '../../../../core/navigation/app_shell.dart';
import '../bloc/reel_bloc.dart';
import '../bloc/reel_event.dart';
import '../../../news/presentation/pages/saved_articles_page.dart';

class ReelBottomNav extends StatelessWidget {
  final AppColorScheme colors;

  /// The app's navigator. The menu sits below it rather than inside a page, so
  /// it cannot find it from its own context.
  final GlobalKey<NavigatorState> navigatorKey;

  /// Which tab the reader is in, as the route stack says.
  final ValueListenable<int> activeTab;

  const ReelBottomNav({
    super.key,
    required this.colors,
    required this.navigatorKey,
    required this.activeTab,
  });

  /// The menu's height, including the home-indicator inset it sits over.
  static double heightFor(BuildContext context) =>
      64 + MediaQuery.paddingOf(context).bottom;

  /// Opens [tab], as a tab rather than as one more page on the pile.
  ///
  /// Every tab's page is opened straight over Home, so moving between tabs
  /// never stacks them and Back from any tab lands on the feed. Tapping the
  /// tab the reader is already in takes them back to its first page.
  ///
  /// Switching tabs is instant: the tab's page appears in place and the pages
  /// it replaces are dropped, rather than sliding in and out.
  void _openTab(int tab, WidgetBuilder builder) {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    final name = AppTabObserver.routeName(tab);
    if (activeTab.value == tab) {
      _clearTo(
        navigator,
        (route) => route.settings.name == name || route.isFirst,
      );
      return;
    }
    navigator.pushAndRemoveUntil(
      PageRouteBuilder<void>(
        settings: RouteSettings(name: name),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        // No transition here, so the theme's (which carries the background
        // artwork) never runs: the page brings its own.
        pageBuilder: (context, _, _) => AppBackdrop(child: builder(context)),
      ),
      (route) => route.isFirst,
    );
  }

  /// Drops every page above the first one [keep] accepts, without the slide
  /// a pop would play for each of them.
  static void _clearTo(
    NavigatorState navigator,
    bool Function(Route<dynamic>) keep,
  ) {
    Route<dynamic>? previous;
    while (true) {
      Route<dynamic>? top;
      // Reads the top route without popping it.
      navigator.popUntil((route) {
        top = route;
        return true;
      });
      final current = top;
      if (current == null || current == previous || keep(current)) return;
      previous = current;
      navigator.removeRoute(current);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: activeTab,
      builder: (context, active, _) {
        return Container(
          height: heightFor(context),
          decoration: BoxDecoration(
            color: colors.bg == AppColorScheme.dark.bg
                ? const Color(0xF2011A29)
                : colors.surface,
            border: Border(top: BorderSide(color: colors.border)),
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
                active: active == 0,
                colors: colors,
                // Home always means "latest news": back to the feed, reloaded
                // from the top rather than restored to wherever the reader
                // had scrolled to.
                onTap: () {
                  final navigator = navigatorKey.currentState;
                  if (navigator != null) {
                    _clearTo(navigator, (route) => route.isFirst);
                  }
                  context.read<ReelBloc>().add(const ReelHomeReselected());
                },
              ),
              _NavItem(
                icon: Icons.search,
                iconFilled: Icons.search,
                label: context.l10n.t('nav.explore'),
                active: active == 1,
                colors: colors,
                onTap: () => _openTab(1, (_) => const ExplorePage()),
              ),
              _NavItem(
                icon: Icons.bookmark_border,
                iconFilled: Icons.bookmark,
                label: 'Saved',
                active: active == 2,
                colors: colors,
                onTap: () => _openTab(
                  2,
                  (_) => const SavedArticlesPage(kind: ArticleListKind.saved),
                ),
              ),
              _NavItem(
                icon: Icons.map_outlined,
                iconFilled: Icons.map,
                label: context.l10n.t('nav.map'),
                active: active == 3,
                colors: colors,
                onTap: () => _openTab(3, (_) => const PoliticalMapPage()),
              ),
              ValueListenableBuilder<int>(
                valueListenable: TokenStorage.changes,
                builder: (context, _, _) => _NavItem(
                  tooltip: TokenStorage.isAuthenticated
                      ? 'Signed in — your account'
                      : 'Guest — sign in from You',
                  icon: TokenStorage.isAuthenticated
                      ? Icons.verified_user_outlined
                      : Icons.person_outline,
                  iconFilled: Icons.person,
                  label: context.l10n.t('nav.you'),
                  active: active == 4,
                  colors: colors,
                  onTap: () => _openTab(4, (_) => const YouPage()),
                ),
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
  final String? tooltip;

  const _NavItem({
    required this.icon,
    required this.iconFilled,
    required this.label,
    required this.active,
    required this.colors,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final color = active
        ? (colors.bg == AppColorScheme.dark.bg
              ? const Color(0xFF86E6F2)
              : colors.accent)
        : colors.ink.withValues(alpha: 0.65);
    return Expanded(
      child: Tooltip(
        message: tooltip ?? '',
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? iconFilled : icon, color: color, size: 24),
              const SizedBox(height: 3),
              Text(
                label,
                style: AppTypography.caption(color).copyWith(fontSize: 9.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
