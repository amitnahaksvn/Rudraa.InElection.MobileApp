import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/news_summary.dart';

/// The summary screens are always on the dark ground, whatever the theme,
/// like the artwork they sit on.
abstract final class SummaryColors {
  static const bg = AppColors.bgDark;
  static const ink = AppColors.inkDark;
  static const inkSoft = AppColors.inkSoftDark;
  static const inkFaint = AppColors.inkFaintDark;
  static const accent = AppColors.accentDark;
  static const onAccent = AppColors.onAccentDark;
  static const gold = AppColors.highlightDark;
  static const card = Color(0xB3062C42); // surface at 70%, over the artwork
  static const cardBorder = Color(0x33A3D8E8);
  static const coral = Color(0xFFF87171);
  static const blue = Color(0xFF60A5FA);
  static const green = Color(0xFF4ADE80);
}

TextStyle summarySerif(double size, {Color color = SummaryColors.ink}) =>
    GoogleFonts.lora(
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
      height: 1.12,
      letterSpacing: -0.01 * size,
    );

TextStyle summarySans(
  double size, {
  Color color = SummaryColors.ink,
  FontWeight weight = FontWeight.w400,
  double height = 1.45,
  double spacing = 0,
}) => GoogleFonts.inter(
  fontSize: size,
  fontWeight: weight,
  color: color,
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
    final end = _day(period.end);
    if (!today.isBefore(start) && !today.isAfter(end)) return 'This Week';
    final lastWeekEnd = today.subtract(Duration(days: today.weekday));
    if (_day(lastWeekEnd) == end) return 'Last Week';
    return 'The Week';
  }
  final days = today.difference(start).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return DateFormat('EEEE').format(start);
  return 'The Day';
}

/// "22 SEP – 28 SEP 2026", or "WEDNESDAY, 30 SEP 2026" for a day.
String periodRange(SummaryPeriod period) {
  if (period.kind == SummaryKind.day) {
    return DateFormat('EEEE, d MMM y').format(period.start).toUpperCase();
  }
  final sameYear = period.start.year == period.end.year;
  final from = DateFormat(sameYear ? 'd MMM' : 'd MMM y').format(period.start);
  final to = DateFormat('d MMM y').format(period.end);
  final range = '$from – $to'.toUpperCase();
  return period.isComplete ? range : '$range · SO FAR';
}

/// "Top 10 Political Events This Week", "… Today", "… On Monday".
String eventsTitle(SummaryPeriod period) {
  final name = periodName(period);
  final when = switch (name) {
    'This Week' || 'Last Week' || 'Today' || 'Yesterday' => name,
    'The Week' => 'That Week',
    'The Day' => 'That Day',
    _ => 'On $name',
  };
  return 'Top ${period.events.length} Political Events $when';
}

String eventDate(DateTime date) => DateFormat('d MMM y').format(date);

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
            kind == SummaryKind.week ? 'Weekly Politics' : 'Daily Politics',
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

Color tagColor(String tag) => switch (tag) {
  'Elections' => SummaryColors.accent,
  'Parliament' || 'Assembly' => SummaryColors.gold,
  'Courts' => const Color(0xFFB79CFF),
  'Economy' => SummaryColors.green,
  'Diplomacy' => SummaryColors.blue,
  'Law & Order' => SummaryColors.coral,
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
            tag,
            style: summarySans(
              size,
              color: SummaryColors.onAccent,
              weight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ),
    ],
  );
}

/// A network photograph that degrades to the navy ground, never to a broken
/// image icon.
class SummaryPhoto extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final Alignment alignment;
  final int? cacheWidth;

  const SummaryPhoto({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.cacheWidth,
  });

  @override
  Widget build(BuildContext context) {
    const blank = ColoredBox(
      color: Color(0xFF0B3A54),
      child: Center(
        child: Icon(
          Icons.account_balance_rounded,
          color: Color(0x5586E6F2),
          size: 48,
        ),
      ),
    );
    final link = url;
    if (link == null) return blank;
    return CachedNetworkImage(
      imageUrl: link,
      fit: fit,
      alignment: alignment,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (_, _) => const ColoredBox(color: Color(0xFF0B3A54)),
      errorWidget: (_, _, _) => blank,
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

/// "3 / 10" in a pill.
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
      style: summarySans(13, weight: FontWeight.w600, height: 1.1),
    ),
  );
}
