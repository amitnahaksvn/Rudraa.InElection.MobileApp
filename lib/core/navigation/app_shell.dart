import 'package:flutter/material.dart';

import '../storage/onboarding_storage.dart';
import '../theme/app_backdrop.dart';
import '../widgets/civic_widgets.dart';
import '../../features/reels/presentation/widgets/reel_bottom_nav.dart';

/// Follows the app's route stack to work out which bottom-menu tab the reader
/// is in, and whether the menu should be showing at all.
///
/// A tab's own page is pushed with [routeName] as its name; everything opened
/// from it sits above it on the stack. So the tab being read is the one whose
/// page is on the stack, and when none is, it is Home.
class AppTabObserver extends NavigatorObserver {
  /// The tab the reader is in: 0 Home, 1 Elections, 3 Map, 4 You. (2 was
  /// Saved; the summary button took its place, and opens a page, not a tab.)
  final ValueNotifier<int> activeTab = ValueNotifier(0);

  /// Whether the top page covers the whole screen — a photograph opened full
  /// screen — so the menu steps aside for it.
  final ValueNotifier<bool> fullScreen = ValueNotifier(false);

  /// Whether a sheet or dialog is open over the page. The summary button
  /// floats above every page, so it steps aside rather than cover one.
  final ValueNotifier<bool> popupOpen = ValueNotifier(false);

  final List<Route<dynamic>> _stack = [];

  static const String _prefix = 'tab/';

  /// The route name a tab's own page is pushed under.
  static String routeName(int tab) => '$_prefix$tab';

  /// Whether [context] is inside a tab's own page, opened from the bottom
  /// menu. Those pages carry no Back button: the menu is always there.
  static bool isTabRoot(BuildContext context) {
    final route = ModalRoute.of(context);
    return route != null && tabOf(route) != null;
  }

  /// The tab [route] is the root page of, or null if it is not one.
  static int? tabOf(Route<dynamic> route) {
    final name = route.settings.name;
    if (name == null || !name.startsWith(_prefix)) return null;
    return int.tryParse(name.substring(_prefix.length));
  }

  void _update() {
    var tab = 0;
    for (final route in _stack) {
      tab = tabOf(route) ?? tab;
    }
    activeTab.value = tab;
    final top = _stack.whereType<PageRoute<dynamic>>().lastOrNull;
    fullScreen.value = top?.fullscreenDialog ?? false;
    popupOpen.value = _stack.lastOrNull is PopupRoute;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (index >= 0 && newRoute != null) {
      _stack[index] = newRoute;
    } else if (index >= 0) {
      _stack.removeAt(index);
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _update();
  }
}

/// The app's frame: every page above, the bottom menu below.
///
/// The menu used to belong to the home feed alone, so any page opened from it
/// — a story, the map, a candidate, the reader's saved list — had none, and the
/// only way anywhere else was back through every page in between. Set here,
/// under the navigator, it is on every page without each of them carrying it.
///
/// It steps aside before onboarding is finished, while the keyboard is up (so
/// a form keeps the room it types into), and under a full-screen photograph.
class AppShell extends StatelessWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final AppTabObserver observer;
  final Widget child;

  const AppShell({
    super.key,
    required this.navigatorKey,
    required this.observer,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final keyboardUp = MediaQuery.viewInsetsOf(context).bottom > 0;
    return ValueListenableBuilder<bool>(
      valueListenable: OnboardingStorage.completed,
      builder: (context, onboarded, _) => ValueListenableBuilder<bool>(
        valueListenable: observer.fullScreen,
        builder: (context, fullScreen, _) {
          final showMenu = onboarded && !keyboardUp && !fullScreen;
          final menuHeight = ReelBottomNav.heightFor(context);
          final column = Column(
            children: [
              Expanded(
                // The menu takes the bottom inset, so the pages above it must
                // not leave room for it a second time.
                child: MediaQuery.removePadding(
                  context: context,
                  removeBottom: showMenu,
                  child: MediaQuery.removeViewPadding(
                    context: context,
                    removeBottom: showMenu,
                    child: child,
                  ),
                ),
              ),
              if (showMenu)
                // Outside every page, so the menu brings what a page's
                // Scaffold would give it: a Material for its text to be set
                // on, and an overlay for its tooltips. The artwork under it
                // shows through the notch around the summary button, carrying
                // on from the page above.
                SizedBox(
                  height: menuHeight,
                  child: AppBackdrop(
                    child: Material(
                      type: MaterialType.transparency,
                      child: Overlay(
                        initialEntries: [
                          OverlayEntry(
                            builder: (context) => ReelBottomNav(
                              colors: civicColors(context),
                              navigatorKey: navigatorKey,
                              activeTab: observer.activeTab,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
          final button = ValueListenableBuilder<bool>(
            valueListenable: observer.popupOpen,
            builder: (context, popupOpen, child) =>
                popupOpen ? const SizedBox.shrink() : child!,
            child: ReelSummaryButton(
              colors: civicColors(context),
              navigatorKey: navigatorKey,
            ),
          );
          // The summary button rides on the menu's top edge, a quarter over the
          // page above it, so it sits over both rather than inside either.
          // Always a Stack, so the navigator inside [column] keeps its place
          // in the tree (and its pages) when the menu comes and goes.
          return Stack(
            children: [
              column,
              if (showMenu)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom:
                      menuHeight -
                      ReelBottomNav.summaryButtonSize *
                          (1 - ReelBottomNav.summaryRise),
                  child: Center(child: button),
                ),
            ],
          );
        },
      ),
    );
  }
}
