import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The app's background artwork: Delhi's skyline at night, in the dark theme's
/// navy.
const String kAppBackgroundAsset = 'assets/branding/app_background.jpg';

/// Paints the background artwork behind [child]: in the dark theme only,
/// unless [always] (the sign-in pages and the summary are always dark).
///
/// Every page route carries its own copy (see [BackdropPageTransitionsBuilder])
/// rather than the app holding one behind the navigator. A page sliding in over
/// another then brings its background with it, instead of the two pages' text
/// showing through each other for the length of the transition.
class AppBackdrop extends StatelessWidget {
  final Widget child;
  final bool always;
  const AppBackdrop({super.key, required this.child, this.always = false});

  /// How far below the page's floor the artwork's own floor sits, as a share
  /// of the page's height. The skyline then starts below where a story's text
  /// usually ends instead of behind its last lines; what is lost is the empty
  /// hills along the artwork's bottom edge.
  static const sink = 0.12;

  @override
  Widget build(BuildContext context) {
    if (!always && Theme.of(context).brightness != Brightness.dark) {
      return child;
    }
    return ColoredBox(
      color: AppColors.bgDark,
      child: Stack(
        fit: StackFit.expand,
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final drop = box.maxHeight.isFinite ? box.maxHeight * sink : 0.0;
              // Taller than the page and anchored to its bottom, so the sky
              // still fills the top with no seam where the artwork begins.
              return OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: box.maxHeight + drop,
                minHeight: box.maxHeight + drop,
                child: const Image(
                  image: AssetImage(kAppBackgroundAsset),
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomCenter,
                ),
              );
            },
          ),
          child,
        ],
      ),
    );
  }
}

/// The platform's usual page transition, with [AppBackdrop] under each page.
class BackdropPageTransitionsBuilder extends PageTransitionsBuilder {
  final PageTransitionsBuilder inner;
  const BackdropPageTransitionsBuilder(this.inner);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => inner.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    // A full-screen photograph keeps its own black ground.
    route.opaque ? AppBackdrop(child: child) : child,
  );
}

/// Page transitions for the dark theme: the defaults, each with the backdrop.
const PageTransitionsTheme backdropPageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: BackdropPageTransitionsBuilder(
      FadeForwardsPageTransitionsBuilder(),
    ),
    TargetPlatform.iOS: BackdropPageTransitionsBuilder(
      CupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.macOS: BackdropPageTransitionsBuilder(
      CupertinoPageTransitionsBuilder(),
    ),
    TargetPlatform.linux: BackdropPageTransitionsBuilder(
      FadeForwardsPageTransitionsBuilder(),
    ),
    TargetPlatform.windows: BackdropPageTransitionsBuilder(
      FadeForwardsPageTransitionsBuilder(),
    ),
    TargetPlatform.fuchsia: BackdropPageTransitionsBuilder(
      FadeForwardsPageTransitionsBuilder(),
    ),
  },
);
