import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/loading_photo.dart';
import '../../domain/news_summary.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/english_date.dart';

/// The summary screens' palette, in the app's current theme.
///
/// The screens set [dark] from the theme as they build (see [apply]), and
/// every piece below them reads the colours from here, so the many small
/// helpers need no context to pass around.
abstract final class SummaryColors {
  /// Whether the summary is on the dark ground. Set by [apply].
  static bool dark = true;

  /// Takes the theme's brightness from [context]; returns it for keying the
  /// screen's content, so a theme change rebuilds every piece in the new
  /// palette.
  static Brightness apply(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    dark = brightness == Brightness.dark;
    return brightness;
  }

  static Color get bg => dark ? AppColors.bgDark : AppColors.bgLight;
  static Color get ink => dark ? AppColors.inkDark : AppColors.inkLight;
  static Color get inkSoft =>
      dark ? AppColors.inkSoftDark : AppColors.inkSoftLight;
  static Color get inkFaint =>
      dark ? AppColors.inkFaintDark : AppColors.inkFaintLight;
  static Color get accent =>
      dark ? AppColors.accentDark : AppColors.accentLight;
  static Color get onAccent =>
      dark ? AppColors.onAccentDark : AppColors.onAccentLight;
  static Color get gold =>
      dark ? AppColors.highlightDark : AppColors.highlightLight;

  /// Cards sit over the artwork, so they are see-through.
  static Color get card =>
      dark ? const Color(0xB3062C42) : const Color(0xD9FFFFFF);
  static Color get cardBorder =>
      dark ? const Color(0x33A3D8E8) : AppColors.borderLight;

  /// Running text: a shade softer than [ink].
  static Color get body =>
      dark ? const Color(0xFFD6E4EC) : const Color(0xFF22394A);

  /// Small print over the ground: dates, sources, hints.
  static Color get meta =>
      dark ? const Color(0xFFDDE8EE) : AppColors.inkSoftLight;

  /// Icons, rules and marks drawn straight on the ground.
  static Color get icon => dark ? Colors.white : AppColors.inkLight;
  static Color get iconOff =>
      dark ? const Color(0x55FFFFFF) : const Color(0x550B2233);
  static Color get rule =>
      dark ? const Color(0x66FFFFFF) : const Color(0x550B2233);
  static Color get dotFaint =>
      dark ? const Color(0xFF5F7C8C) : const Color(0xFF9FB2BF);

  /// The week/day switch and its menu.
  static Color get chipBorder =>
      dark ? const Color(0x99FFFFFF) : const Color(0x660B2233);
  static Color get chipFill =>
      dark ? const Color(0x33001A28) : const Color(0x99FFFFFF);
  static Color get menu =>
      dark ? const Color(0xFF07314A) : AppColors.surfaceLight;

  /// The "TOP EVENT" label behind the rank.
  static Color get accentWash =>
      dark ? const Color(0x333CCBDD) : const Color(0x2207759A);

  /// The ground's own colour, at [opacity]: washes that fade a photograph
  /// into the page.
  static Color ground(double opacity) => bg.withValues(alpha: opacity);

  /// A face for a leader without a photograph.
  static Color get avatar =>
      dark ? const Color(0xFF0D3C57) : AppColors.surface2Light;

  static Color get coral =>
      dark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
  static Color get blue =>
      dark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
  static Color get green =>
      dark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A);
}

TextStyle summarySerif(double size, {Color? color}) => GoogleFonts.lora(
  fontSize: size,
  fontWeight: FontWeight.w700,
  color: color ?? SummaryColors.ink,
  height: 1.12,
  letterSpacing: -0.01 * size,
);

TextStyle summarySans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w400,
  double height = 1.45,
  double spacing = 0,
}) => GoogleFonts.inter(
  fontSize: size,
  fontWeight: weight,
  color: color ?? SummaryColors.ink,
  height: height,
  letterSpacing: spacing,
);

// ── Words ──────────────────────────────────────────────────────────────────

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// "This Week", "Last Week", "The Week"; "Today", "Yesterday", "Monday".
String periodName(SummaryPeriod period, {DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  final start = _day(period.start);
  if (period.kind == SummaryKind.week) {
    // A week is identified by its Monday alone - matching on start, not on
    // whether today falls in [start, end]. end used to always be the week's
    // full calendar Sunday, but now reports only the last day actually
    // updated through (see the API's own fix for a now-incomplete week
    // reporting a future date) - that can be before today even for the
    // current week, so a range check against end would wrongly stop calling
    // it "This Week" the moment a day passes without a fresh update.
    final thisWeekStart = today.subtract(Duration(days: today.weekday - 1));
    if (start == thisWeekStart) return 'This Week';
    if (start == thisWeekStart.subtract(const Duration(days: 7))) {
      return 'Last Week';
    }
    return 'The Week';
  }
  final days = today.difference(start).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return englishDate('EEEE').format(start);
  return 'The Day';
}

/// "Today" where [date] actually is today, else null. An in-progress week's
/// latest day (`period.end`) is whatever day the API last finished updating
/// through - that can lag behind "now" if the backend job hasn't run yet, so
/// callers must not just assume it's always today. Any other day (yesterday
/// included) is shown as its own date rather than a relative word, so a
/// reader always knows exactly which day the data is current through; they
/// fall back to formatting [date] themselves on null.
String? relativeDayLabel(DateTime date, {DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  return _day(date) == today ? 'Today' : null;
}

/// A run of days, as short as still reads clearly: one date where it is a
/// single day ("19 Oct"), the month once where both ends share it
/// ("21 – 27 Sep"), both months where they differ ("28 Sep – 4 Oct"), and
/// both years where those differ ("28 Dec 2025 – 3 Jan 2026"). [withYear]
/// adds the year to the end. [endLabel] stands in for the end's date, as
/// "Today" does for a week still in progress ("12 Oct – Today").
String dayRange(
  DateTime start,
  DateTime end, {
  bool withYear = false,
  String? endLabel,
}) {
  final sameYear = start.year == end.year;
  final sameMonth = sameYear && start.month == end.month;
  if (sameMonth && start.day == end.day) {
    return englishDate(withYear ? 'd MMM y' : 'd MMM').format(start);
  }
  final from = englishDate(
    !sameYear
        ? 'd MMM y'
        : sameMonth && endLabel == null
        ? 'd'
        : 'd MMM',
  ).format(start);
  final to =
      endLabel ??
      englishDate(withYear || !sameYear ? 'd MMM y' : 'd MMM').format(end);
  return '$from – ${tr(to)}';
}

/// "22 – 28 SEP 2026", or "12 OCT – TODAY" / "12 – 14 OCT" while the week is
/// still in progress, matching whichever day it actually last updated
/// through (never a future date), and "19 OCT" on its first day;
/// "WEDNESDAY, 30 SEP 2026" for a day.
String periodRange(SummaryPeriod period, {DateTime? now}) {
  if (period.kind == SummaryKind.day) {
    return englishDate('EEEE, d MMM y').format(period.start).toUpperCase();
  }
  return dayRange(
    period.start,
    period.end,
    withYear: period.isComplete,
    endLabel: period.isComplete ? null : relativeDayLabel(period.end, now: now),
  ).toUpperCase();
}

String eventDate(DateTime date) => englishDate('d MMM y').format(date);

// ── Pieces ─────────────────────────────────────────────────────────────────

/// The brand mark and name over a line saying which summary this is.
class SummaryBrand extends StatelessWidget {
  final SummaryKind kind;
  const SummaryBrand({super.key, required this.kind});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset('assets/branding/logo_mark.png', width: 34, height: 34),
      const SizedBox(width: 8),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            kAppName.toUpperCase(),
            style: summarySans(
              22,
              weight: FontWeight.w800,
              height: 1.0,
              spacing: 1.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            kind == SummaryKind.week
                ? tr('Weekly Politics')
                : tr('Daily Politics'),
            style: summarySans(
              12.5,
              color: SummaryColors.inkSoft,
              height: 1.0,
              weight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ],
  );
}

/// A tag's chip colour. The chips are bright, with dark text, in either
/// theme.
Color tagColor(String tag) => switch (tag) {
  'Elections' => AppColors.accentDark,
  'Parliament' || 'Assembly' => AppColors.highlightDark,
  'Courts' => const Color(0xFFB79CFF),
  'Economy' => const Color(0xFF4ADE80),
  'Diplomacy' => const Color(0xFF60A5FA),
  'Law & Order' => const Color(0xFFF87171),
  'Protest' => const Color(0xFFFB923C),
  'Policy' => const Color(0xFF5EEAD4),
  'Critical' => const Color(0xFFFF5A5A),
  'Developing' => const Color(0xFFFFD27A),
  _ => const Color(0xFFB8C7D1), // a state
};

class SummaryTags extends StatelessWidget {
  final List<String> tags;
  final double size;
  const SummaryTags({super.key, required this.tags, this.size = 13});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final tag in tags)
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: size * 1.05,
            vertical: size * 0.42,
          ),
          decoration: BoxDecoration(
            color: tagColor(tag),
            borderRadius: BorderRadius.circular(40),
          ),
          child: Text(
            tr(tag),
            style: summarySans(
              size,
              color: AppColors.onAccentDark,
              weight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ),
    ],
  );
}

/// A network photograph that degrades to the page's ground, never to a broken
/// image icon.
class SummaryPhoto extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final Alignment alignment;
  final int? cacheWidth;

  /// For a photograph that only colours the page behind the words, blurred out
  /// of recognition: it arrives quietly. Any other loads as every story
  /// photograph does (see [LoadingPhoto]).
  final bool backdrop;

  /// The small copy of [url], shown blurred until [url] has arrived.
  final String? previewUrl;

  const SummaryPhoto({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.cacheWidth,
    this.backdrop = false,
    this.previewUrl,
  });

  @override
  Widget build(BuildContext context) {
    final ground = SummaryColors.dark
        ? const Color(0xFF0B3A54)
        : AppColors.surface2Light;
    final blank = ColoredBox(
      color: ground,
      child: Center(
        child: Icon(
          Icons.account_balance_rounded,
          color: SummaryColors.dark
              ? const Color(0x5586E6F2)
              : const Color(0x5507759A),
          size: 48,
        ),
      ),
    );
    final link = url;
    if (link == null) return blank;
    if (backdrop) {
      // Not a story photo: the wash of colour behind the page.
      return CachedNetworkImage(
        imageUrl: link,
        fit: fit,
        alignment: alignment,
        memCacheWidth: cacheWidth,
        fadeInDuration: const Duration(milliseconds: 200),
        placeholder: (_, _) => ColoredBox(color: ground),
        errorWidget: (_, _, _) => blank,
      );
    }
    return LoadingPhoto(
      url: link,
      previewUrl: previewUrl,
      fit: fit,
      alignment: alignment,
      memCacheWidth: cacheWidth,
      ground: ground,
      errorBuilder: (_) => blank,
    );
  }
}

/// A round button over a photograph.
class SummaryRoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;

  const SummaryRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: const Color(0x99001A28),
      shape: const CircleBorder(side: BorderSide(color: Color(0x40FFFFFF))),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: Colors.white, size: size * 0.55),
        ),
      ),
    ),
  );
}

/// "3 / 10" in a pill: navy in either theme, as it also sits on photographs.
class SummaryCounter extends StatelessWidget {
  final int index;
  final int count;
  const SummaryCounter({super.key, required this.index, required this.count});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0x99001A28),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0x40FFFFFF)),
    ),
    child: Text(
      '$index / $count',
      style: summarySans(
        13,
        color: Colors.white,
        weight: FontWeight.w600,
        height: 1.1,
      ),
    ),
  );
}
