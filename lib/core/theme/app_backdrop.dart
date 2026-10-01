// Newer Flutter keeps CupertinoPageTransitionsBuilder in the cupertino
// library; older Flutter exports it from material.
// ignore: undefined_shown_name
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The app's background artwork: Delhi's skyline at night, in the dark theme's
/// navy.
const String kAppBackgroundAsset = 'assets/branding/app_background.jpg';

/// The light theme's background artwork: the same skyline by day, in pale sky
/// blue.
const String kAppBackgroundLightAsset =
    'assets/branding/app_background_light.jpg';

/// Paints the theme's background artwork behind [child]. [always] paints the
/// dark one whatever the theme (the sign-in pages and the summary are always
/// dark).
///
/// Every page route carries its own copy (see [BackdropPageTransitionsBuilder])
/// rather than the app holding one behind the navigator. A page sliding in over
/// another then brings its background with it, instead of the two pages' text
/// showing through each other for the length of the transition.
class AppBackdrop extends StatelessWidget {
  final Widget child;
  final bool always;

  /// Paints the artwork fainter still, for pages dense with text of their
  /// own (the summary).
  final bool quiet;

  const AppBackdrop({
    super.key,
    required this.child,
    this.always = false,
    this.quiet = false,
  });

  /// How strongly the artwork shows over the page's own colour. Kept faint so
  /// it reads as a backdrop rather than competing with the text over it.
  static const double darkOpacity = 0.55;
  static const double lightOpacity = 0.7;

  /// The [quiet] strengths.
  static const double quietDarkOpacity = 0.35;
  static const double quietLightOpacity = 0.45;

  @override
  Widget build(BuildContext context) {
    final dark = always || Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? AppColors.bgDark : AppColors.bgLight,
        image: DecorationImage(
          image: AssetImage(
            dark ? kAppBackgroundAsset : kAppBackgroundLightAsset,
          ),
          opacity: quiet
              ? (dark ? quietDarkOpacity : quietLightOpacity)
              : (dark ? darkOpacity : lightOpacity),
          // The skyline stays on the floor of the screen on any phone shape;
          // the sky above it is plain, so cropping it costs nothing.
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

/// Page transitions for both themes: the defaults, each with the backdrop.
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
