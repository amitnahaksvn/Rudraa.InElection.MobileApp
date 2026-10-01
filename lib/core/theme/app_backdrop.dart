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

  @override
  Widget build(BuildContext context) {
    if (!always && Theme.of(context).brightness != Brightness.dark) {
      return child;
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.bgDark,
        image: DecorationImage(
          image: AssetImage(kAppBackgroundAsset),
          // The skyline stays on the floor of the screen on any phone shape;
          // the sky above it is plain navy, so cropping it costs nothing.
          fit: BoxFit.cover,
          alignment: Alignment.bottomCenter,
        ),
      ),
      child: child,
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
