import 'dart:math' as math;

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
import '../../../summary/presentation/pages/news_summary_page.dart';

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

  /// The summary button's diameter. It sits apart from the menu, in a notch
  /// [summaryGap] wider than itself all round, with a quarter of it above the
  /// menu's top edge and the rest inside the menu.
  static const double summaryButtonSize = 60;
  static const double summaryGap = 7;
  static const double summaryRise = 0.25;
  static const double _notchRadius = summaryButtonSize / 2 + summaryGap;

  /// How far the notch's (and the button's) centre is below the menu's top edge.
  static const double _notchCentreY = summaryButtonSize * (0.5 - summaryRise);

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
        final dark = colors.bg == AppColorScheme.dark.bg;
        return CustomPaint(
          painter: _NotchedBarPainter(
            fill: dark ? const Color(0xF2011A29) : colors.surface,
            border: colors.border,
            notchRadius: _notchRadius,
            notchCentreY: _notchCentreY,
          ),
          child: Container(
            height: heightFor(context),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).padding.bottom + 6,
              left: 6,
              right: 6,
            ),
            child: Row(
              children: [
                _NavItem(
                  glyph: _NavGlyphKind.home,
                  label: context.l10n.t('nav.home'),
                  active: active == 0,
                  colors: colors,
                  // From any other page, Home goes back to the feed as the
                  // reader left it, on the story they were reading. Tapping
                  // Home again while already on the feed reloads it from the
                  // top, for the latest news.
                  onTap: () {
                    final navigator = navigatorKey.currentState;
                    if (navigator != null && navigator.canPop()) {
                      _clearTo(navigator, (route) => route.isFirst);
                      return;
                    }
                    context.read<ReelBloc>().add(const ReelHomeReselected());
                  },
                ),
                _NavItem(
                  glyph: _NavGlyphKind.explore,
                  label: context.l10n.t('nav.elections'),
                  active: active == 1,
                  colors: colors,
                  onTap: () => _openTab(1, (_) => const ExplorePage()),
                ),
                // The summary button's place; the button itself is the app
                // shell's, above the menu (see [ReelSummaryButton]).
                const Expanded(child: SizedBox()),
                _NavItem(
                  glyph: _NavGlyphKind.map,
                  label: context.l10n.t('nav.map'),
                  active: active == 3,
                  colors: colors,
                  onTap: () => _openTab(3, (_) => const PoliticalMapPage()),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: TokenStorage.changes,
                  builder: (context, _, _) => _NavItem(
                    tooltip: TokenStorage.isAuthenticated
                        ? tr('Signed in — your account')
                        : tr('Guest — sign in from You'),
                    glyph: TokenStorage.isAuthenticated
                        ? _NavGlyphKind.shield
                        : _NavGlyphKind.you,
                    label: context.l10n.t('nav.you'),
                    active: active == 4,
                    colors: colors,
                    onTap: () => _openTab(4, (_) => const YouPage()),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The menu's background: a bar with a round notch cut from the middle of its
/// top edge, for the summary button to sit in with a gap all round.
class _NotchedBarPainter extends CustomPainter {
  final Color fill;
  final Color border;
  final double notchRadius;

  /// How far below the bar's top edge the notch's circle is centred.
  final double notchCentreY;

  const _NotchedBarPainter({
    required this.fill,
    required this.border,
    required this.notchRadius,
    required this.notchCentreY,
  });

  /// The notch's rim and the bar's top edge meet in a short curve rather than
  /// a sharp corner.
  static const double _shoulder = 7;

  Path _edge(Size size) {
    final cx = size.width / 2;
    final r = notchRadius;
    // Where the notch's circle crosses the line [_shoulder] below the top.
    final dy = _shoulder - notchCentreY;
    final dx = math.sqrt(r * r - dy * dy);
    return Path()
      ..moveTo(0, 0)
      ..lineTo(cx - dx - _shoulder, 0)
      ..quadraticBezierTo(cx - dx - 1, 0, cx - dx, _shoulder)
      ..arcToPoint(
        Offset(cx + dx, _shoulder),
        radius: Radius.circular(r),
        // The circle's centre is below the line the arc starts on, so the way
        // round through its bottom is the long one.
        largeArc: notchCentreY > _shoulder,
        clockwise: false,
      )
      ..quadraticBezierTo(cx + dx + 1, 0, cx + dx + _shoulder, 0)
      ..lineTo(size.width, 0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final edge = _edge(size);
    final body = Path.from(edge)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(body, Paint()..color = fill);
    canvas.drawPath(
      edge,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_NotchedBarPainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.notchRadius != notchRadius ||
      old.notchCentreY != notchCentreY;
}

/// The big round button in the middle of the menu, opening the day's
/// politics summary.
class ReelSummaryButton extends StatelessWidget {
  final AppColorScheme colors;

  /// The app's navigator: like the menu, the button sits outside every page.
  final GlobalKey<NavigatorState> navigatorKey;

  const ReelSummaryButton({
    super.key,
    required this.colors,
    required this.navigatorKey,
  });

  @override
  Widget build(BuildContext context) {
    final dark = colors.bg == AppColorScheme.dark.bg;
    const size = ReelBottomNav.summaryButtonSize;
    // No tooltip: outside every page, there is no overlay to show one in.
    return Semantics(
      button: true,
      label: tr('Today in politics'),
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.accentDark,
              AppColors.accentLight,
              AppColors.accentStrongLight,
            ],
            stops: [0, 0.7, 1],
          ),
          boxShadow: [
            BoxShadow(
              color: dark
                  ? const Color(0x73000000)
                  : AppColors.accentLight.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              final navigatorContext = navigatorKey.currentContext;
              if (navigatorContext != null) {
                NewsSummaryPage.open(navigatorContext);
              }
            },
            child: const Center(
              child: CustomPaint(
                size: Size.square(30),
                painter: _SummaryIconPainter(Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lines of text with a pair of sparkles beside them: a summary.
class _SummaryIconPainter extends CustomPainter {
  final Color color;
  const _SummaryIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24-unit grid, like Material's icons.
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()..color = color;
    const line = Radius.circular(1);
    for (final r in const [
      Rect.fromLTWH(3, 5, 11, 2),
      Rect.fromLTWH(3, 11, 11, 2),
      Rect.fromLTWH(3, 17, 7, 2),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(r, line), paint);
    }
    canvas.drawPath(_sparkle(19.5, 6.2, 3.3, 2.3), paint);
    canvas.drawPath(_sparkle(17, 14, 2.5, 1.7), paint);
  }

  /// A four-pointed star centred on ([x], [y]), [tall] from centre to its top
  /// and bottom points and [wide] to its side ones.
  static Path _sparkle(double x, double y, double tall, double wide) {
    final waist = wide * 0.43;
    return Path()
      ..moveTo(x, y - tall)
      ..lineTo(x + waist, y - waist)
      ..lineTo(x + wide, y)
      ..lineTo(x + waist, y + waist)
      ..lineTo(x, y + tall)
      ..lineTo(x - waist, y + waist)
      ..lineTo(x - wide, y)
      ..lineTo(x - waist, y - waist)
      ..close();
  }

  @override
  bool shouldRepaint(_SummaryIconPainter old) => old.color != color;
}

class _NavItem extends StatelessWidget {
  final _NavGlyphKind glyph;
  final String label;
  final bool active;
  final AppColorScheme colors;
  final VoidCallback onTap;
  final String? tooltip;

  const _NavItem({
    required this.glyph,
    required this.label,
    required this.active,
    required this.colors,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final dark = colors.bg == AppColorScheme.dark.bg;
    final accent = dark ? AppColors.accentDark : colors.accent;
    final color = active ? accent : colors.ink.withValues(alpha: 0.65);
    return Expanded(
      child: Tooltip(
        message: tooltip ?? '',
        child: Semantics(
          selected: active,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // The selected tab's icon turns solid, lifts a little and
                // glows in a soft halo of the accent, so which one it is shows
                // at a glance rather than by a shade of colour.
                SizedBox(
                  width: 52,
                  height: 28,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: -6,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: active ? 1 : 0,
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    accent.withValues(
                                      alpha: dark ? 0.34 : 0.28,
                                    ),
                                    accent.withValues(alpha: 0),
                                  ],
                                  stops: const [0, 0.7],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      AnimatedSlide(
                        duration: const Duration(milliseconds: 180),
                        offset: Offset(0, active ? -2 / 24 : 0),
                        child: CustomPaint(
                          size: const Size.square(24),
                          painter: _NavGlyphPainter(
                            kind: glyph,
                            filled: active,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: AppTypography.caption(color).copyWith(
                    fontSize: 9.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The menu's icons, drawn here on a 24-point grid: outline when the tab is not
/// selected, solid when it is.
enum _NavGlyphKind { home, explore, map, you, shield }

class _NavGlyphPainter extends CustomPainter {
  final _NavGlyphKind kind;
  final bool filled;
  final Color color;

  const _NavGlyphPainter({
    required this.kind,
    required this.filled,
    required this.color,
  });

  static Path _poly(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    // The detail of a solid icon is cut out of it, not drawn over it.
    final cut = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final cutFill = Paint()..blendMode = BlendMode.clear;

    void solid(Path body, {Path? detail, List<Path> lines = const []}) {
      canvas.saveLayer(const Rect.fromLTWH(-2, -2, 28, 28), Paint());
      canvas.drawPath(body, fill);
      canvas.drawPath(body, stroke);
      if (detail != null) canvas.drawPath(detail, cutFill);
      for (final l in lines) {
        canvas.drawPath(l, cut);
      }
      canvas.restore();
    }

    switch (kind) {
      case _NavGlyphKind.home:
        final body = _poly(const [
          Offset(3.5, 11.2),
          Offset(12, 4),
          Offset(20.5, 11.2),
          Offset(20.5, 21),
          Offset(14.8, 21),
          Offset(14.8, 15.2),
          Offset(9.2, 15.2),
          Offset(9.2, 21),
          Offset(3.5, 21),
        ]);
        filled ? solid(body) : canvas.drawPath(body, stroke);
      case _NavGlyphKind.explore:
        final ring = Path()
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9));
        final needle = _poly(const [
          Offset(15.8, 8.2),
          Offset(13.7, 13.7),
          Offset(8.2, 15.8),
          Offset(10.3, 10.3),
        ]);
        if (filled) {
          solid(ring, detail: needle);
        } else {
          canvas.drawPath(ring, stroke);
          canvas.drawPath(needle, stroke);
        }
      case _NavGlyphKind.map:
        final body = _poly(const [
          Offset(9, 4),
          Offset(3, 6.2),
          Offset(3, 20),
          Offset(9, 17.8),
          Offset(15, 20),
          Offset(21, 17.8),
          Offset(21, 4),
          Offset(15, 6.2),
        ]);
        final folds = [
          Path()
            ..moveTo(9, 4)
            ..lineTo(9, 17.8),
          Path()
            ..moveTo(15, 6.2)
            ..lineTo(15, 20),
        ];
        if (filled) {
          solid(body, lines: folds);
        } else {
          canvas.drawPath(body, stroke);
          for (final f in folds) {
            canvas.drawPath(f, stroke);
          }
        }
      case _NavGlyphKind.you:
        final head = Path()
          ..addOval(
            Rect.fromCircle(
              center: const Offset(12, 8),
              radius: filled ? 4.5 : 4,
            ),
          );
        final shoulders = Path()
          ..arcTo(
            Rect.fromCircle(center: const Offset(12, 20.5), radius: 7.5),
            math.pi,
            math.pi,
            true,
          );
        if (filled) {
          canvas.drawPath(head, fill);
          canvas.drawPath(shoulders..close(), fill);
          canvas.drawPath(shoulders, stroke);
        } else {
          canvas.drawPath(head, stroke);
          canvas.drawPath(shoulders, stroke);
        }
      case _NavGlyphKind.shield:
        final body = Path()
          ..moveTo(12, 3)
          ..lineTo(19.5, 6)
          ..lineTo(19.5, 11.5)
          ..cubicTo(19.5, 16, 16.5, 19.5, 12, 21)
          ..cubicTo(7.5, 19.5, 4.5, 16, 4.5, 11.5)
          ..lineTo(4.5, 6)
          ..close();
        final tick = Path()
          ..moveTo(8.8, 12)
          ..lineTo(11, 14.2)
          ..lineTo(15.2, 9.8);
        if (filled) {
          solid(body, lines: [tick]);
        } else {
          canvas.drawPath(body, stroke);
          canvas.drawPath(tick, stroke);
        }
    }
  }

  @override
  bool shouldRepaint(_NavGlyphPainter old) =>
      old.kind != kind || old.filled != filled || old.color != color;
}
