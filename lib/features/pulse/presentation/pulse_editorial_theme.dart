import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../data/pulse_event.dart';

/// Visual identity for a single Pulse domain (Briefing, Conflict, Festival,
/// Sports, Summit, Tour, StateElection, UnionBudget).
///
/// Harmonizes with Rudraa's light (`#F3F7F9`) and dark (`#002336`) surfaces
/// while giving each Pulse type an unmistakable, magazine-grade mood.
class PulseTheme {
  final Color accent;
  final Color secondary;
  final Color onAccent;
  final List<Color> heroGradient;
  final Color heroPillBg;
  final Color heroPillText;
  final IconData icon;
  final String kicker;

  const PulseTheme({
    required this.accent,
    required this.secondary,
    required this.onAccent,
    required this.heroGradient,
    required this.heroPillBg,
    required this.heroPillText,
    required this.icon,
    required this.kicker,
  });

  static PulseTheme of(BuildContext context, PulseEvent event) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final type = event.type;
    if (type == 'UnionBudget') {
      return PulseTheme(
        accent: dark ? const Color(0xFFE86A73) : const Color(0xFF9E1B32),
        secondary: dark ? const Color(0xFFF5B544) : const Color(0xFF9A5C00),
        onAccent: Colors.white,
        heroGradient: const [
          Color(0xFF4A0E1B),
          Color(0xFF280813),
          Color(0xFF071926),
        ],
        heroPillBg: const Color(0x40E86A73),
        heroPillText: const Color(0xFFFFD6D9),
        icon: Icons.account_balance_wallet_rounded,
        kicker: 'UNION BUDGET',
      );
    }
    return switch (type) {
      'Conflict' => PulseTheme(
        accent: dark ? const Color(0xFFF87171) : const Color(0xFFC81E1E),
        secondary: dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        onAccent: Colors.white,
        heroGradient: const [
          Color(0xFF3E0D15),
          Color(0xFF1E0910),
          Color(0xFF071622),
        ],
        heroPillBg: const Color(0x40EF4444),
        heroPillText: const Color(0xFFFECACA),
        icon: Icons.radar_rounded,
        kicker: 'SITUATION BRIEF',
      ),
      'Festival' => PulseTheme(
        accent: dark ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
        secondary: dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        onAccent: dark ? const Color(0xFF1A0E0C) : Colors.white,
        heroGradient: const [
          Color(0xFF6B2609),
          Color(0xFF3C1609),
          Color(0xFF180D0B),
        ],
        heroPillBg: const Color(0x40FB923C),
        heroPillText: const Color(0xFFFED7AA),
        icon: Icons.temple_hindu_rounded,
        kicker: 'PILGRIMAGE & FESTIVAL',
      ),
      'Sports' => PulseTheme(
        accent: dark ? const Color(0xFF34D399) : const Color(0xFF047857),
        secondary: dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        onAccent: dark ? const Color(0xFF022C22) : Colors.white,
        heroGradient: const [
          Color(0xFF1E1B4B),
          Color(0xFF0F2942),
          Color(0xFF064E3B),
        ],
        heroPillBg: const Color(0x4034D399),
        heroPillText: const Color(0xFFA7F3D0),
        icon: Icons.emoji_events_rounded,
        kicker: 'TOURNAMENT HUB',
      ),
      'Summit' => PulseTheme(
        accent: dark ? const Color(0xFF22DCEE) : const Color(0xFF07759A),
        secondary: dark ? const Color(0xFFF5B544) : const Color(0xFF9A5C00),
        onAccent: dark ? const Color(0xFF03141F) : Colors.white,
        heroGradient: const [
          Color(0xFF063649),
          Color(0xFF041F2E),
          Color(0xFF0D1E2E),
        ],
        heroPillBg: const Color(0x3822DCEE),
        heroPillText: const Color(0xFF99F6FF),
        icon: Icons.public_rounded,
        kicker: 'GLOBAL SUMMIT',
      ),
      'StateElection' => PulseTheme(
        accent: dark ? const Color(0xFF3CCBDD) : const Color(0xFF07759A),
        secondary: dark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
        onAccent: dark ? const Color(0xFF002331) : Colors.white,
        heroGradient: const [
          Color(0xFF0D3A58),
          Color(0xFF062136),
          Color(0xFF181C36),
        ],
        heroPillBg: const Color(0x40F59E0B),
        heroPillText: const Color(0xFFFDE68A),
        icon: Icons.how_to_vote_rounded,
        kicker: 'ASSEMBLY ELECTION',
      ),
      'ParliamentSession' || 'Briefing' => PulseTheme(
        accent: dark ? const Color(0xFFF5B544) : const Color(0xFF9A5C00),
        secondary: dark ? const Color(0xFF3CCBDD) : const Color(0xFF07759A),
        onAccent: dark ? const Color(0xFF1F1300) : Colors.white,
        heroGradient: const [
          Color(0xFF103247),
          Color(0xFF072133),
          Color(0xFF041421),
        ],
        heroPillBg: const Color(0x3DF5B544),
        heroPillText: const Color(0xFFFDE68A),
        icon: Icons.article_rounded,
        kicker: type == 'ParliamentSession' ? 'PARLIAMENT' : 'POLICY BRIEFING',
      ),
      _ => PulseTheme(
        accent: dark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
        secondary: dark ? const Color(0xFFF5B544) : const Color(0xFF9A5C00),
        onAccent: dark ? const Color(0xFF041B2B) : Colors.white,
        heroGradient: const [
          Color(0xFF0C3B5E),
          Color(0xFF07233B),
          Color(0xFF041422),
        ],
        heroPillBg: const Color(0x3D38BDF8),
        heroPillText: const Color(0xFFBAE6FD),
        icon: Icons.flight_takeoff_rounded,
        kicker: 'STATE VISIT',
      ),
    };
  }
}

/// Crisp, true-scale mobile typography helpers for redesigned Pulse pages.
/// Unlike the legacy 850px FittedBox canvas, sizes here are logical points.
TextStyle pulseEdSans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
  double height = 1.38,
  double? letterSpacing,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: height,
  letterSpacing: letterSpacing,
);

TextStyle pulseEdSerif(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w700,
  double height = 1.15,
}) => GoogleFonts.lora(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: height,
);

/// Clean, compact section header with a slim vertical accent bar.
Widget pulseEdSectionHeader(
  BuildContext context,
  String title, {
  required Color accent,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final c = civicColors(context);
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Container(
          width: 3.5,
          height: 16,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Expanded(
          child: Text(
            title.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: pulseEdSans(
              12,
              color: c.ink,
              weight: FontWeight.w800,
              letterSpacing: 0.7,
              height: 1.2,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel,
                    style: pulseEdSans(
                      12.5,
                      color: accent,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: accent, size: 17),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// Editorial fallback content so flagship Pulse events never look sparse if the
/// live API omits `about`, `why`, `focus`, or `participants`.
///
/// Server fields ALWAYS take precedence when present.
class PulseEditorialFallback {
  final String? about;
  final String? takeaway;
  final List<String> focus;
  final List<({String name, String flag})> participants;
  final List<({String code, String name, Color color})> franchises;

  const PulseEditorialFallback({
    this.about,
    this.takeaway,
    this.focus = const [],
    this.participants = const [],
    this.franchises = const [],
  });

  static const _iplTeams = <({String code, String name, Color color})>[
    (code: 'CSK', name: 'Chennai Super Kings', color: Color(0xFFFACC15)),
    (code: 'MI', name: 'Mumbai Indians', color: Color(0xFF3B82F6)),
    (
      code: 'RCB',
      name: 'Royal Challengers Bengaluru',
      color: Color(0xFFEF4444),
    ),
    (code: 'KKR', name: 'Kolkata Knight Riders', color: Color(0xFFA855F7)),
    (code: 'SRH', name: 'Sunrisers Hyderabad', color: Color(0xFFF97316)),
    (code: 'GT', name: 'Gujarat Titans', color: Color(0xFF14B8A6)),
    (code: 'LSG', name: 'Lucknow Super Giants', color: Color(0xFF06B6D4)),
    (code: 'PBKS', name: 'Punjab Kings', color: Color(0xFFDC2626)),
    (code: 'RR', name: 'Rajasthan Royals', color: Color(0xFFEC4899)),
    (code: 'DC', name: 'Delhi Capitals', color: Color(0xFF2563EB)),
  ];

  /// Looks up rich editorial fallbacks by event name/type so pages stay
  /// engaging even when the database record only has minimal fields.
  static PulseEditorialFallback forEvent(PulseEvent event) {
    final lower = event.name.toLowerCase();
    if (lower.contains('union budget') || event.type == 'UnionBudget') {
      return const PulseEditorialFallback(
        about:
            'The Centre presents India’s annual accounts, tax proposals, and infrastructure spending roadmap — balancing growth against a tighter fiscal deficit.',
        takeaway: 'Capex push, income tax & deficit path for FY 2027–28',
        focus: [
          'Capital spending',
          'Fiscal deficit path',
          'Manufacturing & MSMEs',
          'Tax & STT review',
        ],
      );
    }
    if (lower.contains('census')) {
      return const PulseEditorialFallback(
        about:
            'India’s 16th Census — and its first fully digital count — records every household and person along with caste enumeration across 16 languages.',
        takeaway: 'India’s first fully digital population & caste count',
        focus: [
          'Caste enumeration',
          'Digital mobile collection',
          'Online self-enumeration',
          'Data quality & coverage',
        ],
      );
    }
    if (lower.contains('trade deal')) {
      return const PulseEditorialFallback(
        about:
            'India and the United States are in the final stretch of negotiating a bilateral trade agreement targeting \$500B in annual trade by 2030.',
        takeaway: 'Last-mile tariff talks balancing exports & farm safeguards',
        focus: [
          'Tariffs on Indian goods',
          'Protecting farm interests',
          'Textiles & exports',
          'US energy & tech imports',
        ],
      );
    }
    if (event.type == 'ParliamentSession' || lower.contains('parliament')) {
      return const PulseEditorialFallback(
        about:
            'Both Houses of Parliament convene to debate key government legislation, supplementary grants, and Opposition motions.',
        takeaway: 'Bills, committee reports & floor debates in both Houses',
        focus: [
          'Key legislation & Bills',
          'Supplementary grants',
          'Committee reports',
          'Opposition debates',
        ],
      );
    }
    if (lower.contains('us-iran') ||
        lower.contains('us–iran') ||
        lower.contains('iran')) {
      return const PulseEditorialFallback(
        about:
            'Triggered by strikes on Iran, the confrontation has disrupted oil and shipping through the Strait of Hormuz — directly affecting global energy prices.',
        takeaway: 'Strait of Hormuz shipping & blockade standoff',
        participants: [
          (name: 'USA', flag: '🇺🇸'),
          (name: 'Israel', flag: '🇮🇱'),
          (name: 'Iran', flag: '🇮🇷'),
        ],
      );
    }
    if (lower.contains('russia') && lower.contains('ukraine')) {
      return const PulseEditorialFallback(
        about:
            'Nearly five years since the full-scale invasion, diplomatic tracks are testing short holiday ceasefires and prisoner exchanges alongside frontline fighting.',
        takeaway: 'Ceasefire windows, POW swaps & diplomatic tracks',
        participants: [
          (name: 'Russia', flag: '🇷🇺'),
          (name: 'Ukraine', flag: '🇺🇦'),
        ],
      );
    }
    if (lower.contains('kumbh')) {
      return const PulseEditorialFallback(
        about:
            'The Simhastha Kumbh on the Godavari at Nashik and Trimbakeshwar returns once every 12 years, centred around three auspicious Amrit Snan bathing days.',
        takeaway: 'Once-in-12-years Simhastha Kumbh & Amrit Snan dates',
      );
    }
    if (lower.contains('sabarimala')) {
      return const PulseEditorialFallback(
        about:
            'The Mandala–Makaravilakku season at Kerala’s Lord Ayyappa shrine draws lakhs of devotees via Virtual-Q online slots and regulated spot bookings.',
        takeaway: 'Mandala Pooja, Makaravilakku & daily darshan updates',
      );
    }
    if (lower.contains('magh mela')) {
      return const PulseEditorialFallback(
        about:
            'An annual sacred gathering at the Prayagraj Sangam featuring six major bathing days, anchored by Paush Purnima and Mauni Amavasya.',
        takeaway: 'Six bathing days, 35 ghats & Prayagraj Sangam guide',
      );
    }
    if (lower.contains('ipl') || event.type == 'Sports') {
      return const PulseEditorialFallback(
        about:
            'Ten franchises battle across auction tables and stadiums for cricket’s biggest T20 trophy, with major trades and fresh squad rebuilds under way.',
        takeaway: 'Auction purses, marquee trades & 10-team squad watch',
        franchises: _iplTeams,
      );
    }
    if (lower.contains('g20')) {
      return const PulseEditorialFallback(
        about:
            'Leaders of the world’s largest economies meet to negotiate trade, energy security, global growth, and AI governance — with major bilateral talks on the sidelines.',
        takeaway: 'Global growth, AI rules & India–US sidelines talks',
      );
    }
    if (lower.contains('brics')) {
      return const PulseEditorialFallback(
        about:
            'Major emerging economies convene on trade, cross-border payments, development finance, and multipolar global governance.',
        takeaway: 'New Delhi Declaration, trade rules & payment links',
      );
    }
    if (lower.contains('four-nation')) {
      return const PulseEditorialFallback(
        about:
            'A high-velocity diplomatic tour across Europe and North America covering strategic partnerships, bilateral trade deals, and the G20 Summit.',
        takeaway: '4 countries in 8 days: Prague, Ottawa, Miami & Brussels',
        participants: [
          (name: 'Czechia', flag: '🇨🇿'),
          (name: 'Canada', flag: '🇨🇦'),
          (name: 'USA', flag: '🇺🇸'),
          (name: 'Belgium', flag: '🇧🇪'),
        ],
      );
    }
    if (lower.contains('canada')) {
      return const PulseEditorialFallback(
        about:
            'The first bilateral visit to Canada by an Indian Prime Minister since 2015 — resetting ties with trade, defence, energy, and mobility agreements.',
        takeaway: '21 pacts & trade agreement talks concluded in Ottawa',
        participants: [
          (name: 'India', flag: '🇮🇳'),
          (name: 'Canada', flag: '🇨🇦'),
        ],
      );
    }
    return PulseEditorialFallback(
      about: event.tagline,
      takeaway: event.tagline,
    );
  }

  /// Resolves the best 1–2 sentence reader hook for an event, preferring the
  /// server's `about` or `why` before falling back to curated context.
  static String? hookFor(PulseEvent event) {
    for (final key in const ['about', 'why']) {
      final raw = event.details[key];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    }
    final fallback = forEvent(event).about;
    if (fallback != null && fallback.trim().isNotEmpty) return fallback.trim();
    final tag = event.tagline?.trim();
    return (tag != null && tag.isNotEmpty) ? tag : null;
  }

  /// Short single-line summary for compact list/digest rows.
  static String oneLineFor(PulseEvent event) {
    final tag = event.tagline?.trim();
    if (tag != null && tag.isNotEmpty) return tag;
    return forEvent(event).takeaway ??
        hookFor(event) ??
        'Follow live developments and key milestones.';
  }
}

/// Shared clean card container used across redesigned Pulse screens.
Widget pulseEdCard(
  BuildContext context, {
  required Widget child,
  EdgeInsets padding = const EdgeInsets.all(14),
  Color? background,
  Color? borderColor,
  Color? leftAccent,
  double radius = 16,
  VoidCallback? onTap,
}) {
  final c = civicColors(context);
  final bg = background ?? c.surface;
  final border = borderColor ?? c.border;
  Widget content = Padding(padding: padding, child: child);
  if (leftAccent != null) {
    content = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: 3.5, color: leftAccent),
          Expanded(child: content),
        ],
      ),
    );
  }
  return Material(
    color: bg,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: border, width: 1),
    ),
    child: onTap == null ? content : InkWell(onTap: onTap, child: content),
  );
}

/// Compact live/upcoming/ended status pill.
Widget pulseEdStatusPill(
  String label, {
  required Color color,
  Color? background,
  Color? textColor,
  bool dot = true,
}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
  decoration: BoxDecoration(
    color: background ?? color.withValues(alpha: 0.16),
    borderRadius: BorderRadius.circular(999),
    border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (dot) ...[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
      ],
      Text(
        label.toUpperCase(),
        style: pulseEdSans(
          10.5,
          color: textColor ?? color,
          weight: FontWeight.w800,
          letterSpacing: 0.5,
          height: 1.1,
        ),
      ),
    ],
  ),
);

/// Clean helper to get color scheme quickly inside Pulse widgets.
AppColorScheme pulseColors(BuildContext context) => civicColors(context);
