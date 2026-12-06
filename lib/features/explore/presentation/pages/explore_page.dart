import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../candidates/presentation/pages/candidates_page.dart';
import '../../../finance/presentation/pages/donors_page.dart';
import '../../../manifesto/presentation/pages/manifesto_page.dart';
import '../../../parties/presentation/pages/party_list_page.dart';
import '../../../schemes/presentation/pages/schemes_page.dart';
import '../../../summary/presentation/pages/news_summary_page.dart';
import '../../../map/presentation/pages/political_map_page.dart';
import 'elections_page.dart';
import '../../../../core/localization/app_localizations.dart';

/// Each destination has a pair of colours of its own, for its icon and the
/// light it casts on its card.
const _weekly = [Color(0xFFF97316), Color(0xFFFBBF24)];
const _elections = [Color(0xFF3B82F6), Color(0xFF8B5CF6)];
const _parties = [Color(0xFFEC4899), Color(0xFFF97316)];
const _candidates = [Color(0xFF14B8A6), Color(0xFF22C55E)];
const _manifesto = [Color(0xFF8B5CF6), Color(0xFFEC4899)];
const _schemes = [Color(0xFF22C55E), Color(0xFF84CC16)];
const _funding = [Color(0xFFF59E0B), Color(0xFFF97316)];

class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});

  // The Manifesto Tracker, Government Schemes and Political Funding links are
  // hidden for now; flip to bring them back.
  static const _showHiddenFeatures = false;

  // The Weekly Politics card is hidden for now; flip to bring it back.
  static const _showWeeklyPolitics = false;

  /// Below this height (an iPhone SE, the 375×667 window an iPad gives this
  /// iPhone app, a 360pt-wide Android phone) the page is set closer, so every
  /// destination is on screen without a scroll, as on a taller phone. The
  /// same short screens the feed sets closer.
  static const double compactBelow = 700;

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      body: LayoutBuilder(
        builder: (context, page) {
          final compact = page.maxHeight < compactBelow;
          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 840),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    compact ? 4 : 12,
                    20,
                    compact ? 16 : 32,
                  ),
                  children: [
                    SizedBox(height: compact ? 4 : 8),
                    Text(
                      tr('Elections'),
                      style: GoogleFonts.lora(
                        color: c.ink,
                        fontSize: compact ? 27 : 32,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                    SizedBox(height: compact ? 4 : 8),
                    Text(
                      tr(
                        'Know who represents you. Understand what your vote decides.',
                      ),
                      style: GoogleFonts.publicSans(
                        color: c.inkSoft,
                        fontSize: compact ? 14 : 15,
                        height: compact ? 1.4 : 1.45,
                      ),
                    ),
                    SizedBox(height: compact ? 12 : 22),
                    if (_showWeeklyPolitics) ...[
                      _FeatureCard(
                        colors: c,
                        tint: _weekly,
                        eyebrow: tr('Weekly Politics'),
                        title: tr('This week in Indian politics'),
                        subtitle: tr(
                          'The top ten events, the leaders and what it means',
                        ),
                        action: tr('Open the summary'),
                        icon: Icons.newspaper_rounded,
                        onTap: () => NewsSummaryPage.open(context),
                      ),
                      const SizedBox(height: 14),
                    ],
                    _FeatureCard(
                      compact: compact,
                      colors: c,
                      tint: _elections,
                      eyebrow: tr('Lok Sabha'),
                      title: tr('India General Elections'),
                      subtitle: tr(
                        'Explore the vote that shapes the Lok Sabha',
                      ),
                      action: tr('Explore results'),
                      icon: Icons.how_to_vote_rounded,
                      // The house itself, faintly, in place of the icon.
                      art: const _HouseArt(),
                      onTap: () => _open(context, const ElectionsPage()),
                      secondAction: tr('Election map'),
                      onSecond: () => _open(context, const PoliticalMapPage()),
                    ),
                    _Section(
                      title: tr('Know your representatives'),
                      compact: compact,
                      colors: c,
                      tint: _parties,
                    ),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final tiles = [
                          _Tile(
                            compact: compact,
                            colors: c,
                            tint: _parties,
                            icon: Icons.flag_rounded,
                            title: tr('Political Parties'),
                            subtitle: tr(
                              'The ideas, symbols and people behind each party',
                            ),
                            onTap: () => _open(context, const PartyListPage()),
                          ),
                          _Tile(
                            compact: compact,
                            colors: c,
                            tint: _candidates,
                            icon: Icons.co_present_rounded,
                            title: tr('Candidates'),
                            subtitle: tr('Meet the people seeking your vote'),
                            onTap: () => _open(context, const CandidatesPage()),
                          ),
                        ];
                        // Side by side on every phone, a 360pt Android and an
                        // iPhone SE as much as an iPhone 17, so the page looks
                        // the same on each and both are on screen; stacked only
                        // at large text sizes.
                        if (constraints.maxWidth < 280 ||
                            MediaQuery.textScalerOf(context).scale(1) > 1.2) {
                          return Column(
                            children: [
                              tiles[0],
                              const SizedBox(height: 12),
                              tiles[1],
                            ],
                          );
                        }
                        // Equal in height, each as tall as its text wraps to
                        // at its own width (see EqualHeightRow).
                        return EqualHeightRow(
                          children: [
                            Expanded(child: tiles[0]),
                            const SizedBox(width: 12),
                            Expanded(child: tiles[1]),
                          ],
                        );
                      },
                    ),
                    if (_showHiddenFeatures) ...[
                      _Section(
                        title: tr('From promises to everyday life'),
                        colors: c,
                        tint: _manifesto,
                      ),
                      _Row(
                        colors: c,
                        tint: _manifesto,
                        icon: Icons.fact_check_rounded,
                        title: tr('Manifesto tracker'),
                        subtitle: tr('Follow promises and recorded progress'),
                        onTap: () => _open(context, const ManifestoPage()),
                      ),
                      const SizedBox(height: 10),
                      _Row(
                        colors: c,
                        tint: _schemes,
                        icon: Icons.volunteer_activism_rounded,
                        title: tr('Government schemes'),
                        subtitle: tr('Find benefits and how to apply'),
                        onTap: () => _open(context, const SchemesPage()),
                      ),
                      _Section(
                        title: tr('Follow the money'),
                        colors: c,
                        tint: _funding,
                      ),
                      _Row(
                        colors: c,
                        tint: _funding,
                        icon: Icons.currency_rupee_rounded,
                        title: tr('Political funding'),
                        subtitle: tr(
                          'Trace contributions to political parties',
                        ),
                        onTap: () => _open(context, const DonorsPage()),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}

/// A destination's icon: white on a tile of its two colours, lit from above
/// and glowing beneath.
class _IconBadge extends StatelessWidget {
  final IconData icon;
  final List<Color> tint;
  final double size;
  const _IconBadge({
    required this.icon,
    required this.tint,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.3),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: tint,
      ),
      boxShadow: [
        BoxShadow(
          color: tint.first.withValues(alpha: 0.45),
          blurRadius: size * 0.3,
          offset: Offset(0, size * 0.12),
        ),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.3),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.center,
        colors: [
          Colors.white.withValues(alpha: 0.28),
          Colors.white.withValues(alpha: 0),
        ],
      ),
    ),
    child: Icon(icon, color: Colors.white, size: size * 0.54),
  );
}

/// The light a destination casts on its card, from the top right corner.
class _Glow extends StatelessWidget {
  final Color color;
  const _Glow(this.color);

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(1, -1),
            radius: 1.25,
            colors: [color.withValues(alpha: 0.26), color.withValues(alpha: 0)],
          ),
        ),
      ),
    ),
  );
}

/// A destination's icon again, huge and faint, tilted into a card's corner.
class _Watermark extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const _Watermark({
    required this.icon,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) => Positioned(
    right: -size * 0.16,
    bottom: -size * 0.2,
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: -0.2,
          child: Icon(icon, size: size, color: color.withValues(alpha: 0.11)),
        ),
      ),
    ),
  );
}

/// The Lok Sabha as it sits, in rows of dots: the elections card's artwork.
///
/// Kept to the corner under the subtitle and beside the button: drawn larger,
/// its top rows ran under the subtitle's last words on every phone.
class _HouseArt extends StatelessWidget {
  const _HouseArt();

  @override
  Widget build(BuildContext context) => Positioned(
    right: -26,
    bottom: -6,
    width: 150,
    height: 75,
    child: IgnorePointer(
      child: ExcludeSemantics(child: CustomPaint(painter: _HousePainter())),
    ),
  );
}

class _HousePainter extends CustomPainter {
  static const _blocks = [
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFF97316),
    Color(0xFFFBBF24),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height);
    final outer = size.width / 2;
    const rows = 5;
    final gap = outer * 0.56 / rows;
    final paint = Paint();
    for (var i = 0; i < rows; i++) {
      final r = outer * 0.44 + gap * (i + 0.5);
      final n = (math.pi * r / (gap * 1.05)).floor();
      for (var j = 0; j < n; j++) {
        final along = (j + 0.5) / n;
        final angle = math.pi * (1 - along);
        final block = (along * _blocks.length).floor().clamp(
          0,
          _blocks.length - 1,
        );
        paint.color = _blocks[block].withValues(alpha: 0.3);
        canvas.drawCircle(
          centre + Offset(math.cos(angle) * r, -math.sin(angle) * r),
          gap * 0.36,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HousePainter old) => false;
}

class _Section extends StatelessWidget {
  final String title;
  final bool compact;
  final AppColorScheme colors;
  final List<Color> tint;
  const _Section({
    required this.title,
    required this.colors,
    required this.tint,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(2, compact ? 16 : 28, 2, compact ? 8 : 12),
    child: Row(
      children: [
        Container(
          width: 18,
          height: 4,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: LinearGradient(colors: tint),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: GoogleFonts.publicSans(
              color: colors.accent,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),
      ],
    ),
  );
}

/// A destination Explore leads with: large, lit in its own colours, with its
/// icon, its artwork in the corner and a clear action.
class _FeatureCard extends StatelessWidget {
  final AppColorScheme colors;
  final List<Color> tint;
  final String eyebrow;
  final String title;
  final String subtitle;
  final String action;
  final IconData icon;

  /// Artwork for the card's corner; the icon, huge and faint, when null.
  final Widget? art;
  final VoidCallback onTap;

  /// A second way in, beside [action].
  final String? secondAction;
  final VoidCallback? onSecond;

  /// Set closer, for a short screen.
  final bool compact;

  const _FeatureCard({
    this.compact = false,
    required this.colors,
    required this.tint,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.icon,
    this.art,
    required this.onTap,
    this.secondAction,
    this.onSecond,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [tint.last.withValues(alpha: 0.9), c.border, c.border],
        ),
        boxShadow: [
          BoxShadow(
            color: tint.first.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(1.3),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(22.7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              _Glow(tint.last),
              art ?? _Watermark(icon: icon, color: tint.last, size: 150),
              Padding(
                padding: EdgeInsets.all(compact ? 16 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _IconBadge(
                          icon: icon,
                          tint: tint,
                          size: compact ? 42 : 54,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            eyebrow.toUpperCase(),
                            style: GoogleFonts.publicSans(
                              color: c.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        // Beside the eyebrow, where it costs no height.
                        if (secondAction != null)
                          Flexible(
                            child: Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                onTap: onSecond,
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  padding: compact
                                      ? const EdgeInsets.fromLTRB(12, 6, 14, 6)
                                      : const EdgeInsets.fromLTRB(13, 8, 15, 8),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    color: c.surface,
                                    border: Border.all(color: c.accent),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.map_rounded,
                                        color: c.accent,
                                        size: 17,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          secondAction!,
                                          style: GoogleFonts.publicSans(
                                            color: c.accent,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: compact ? 10 : 16),
                    Text(
                      title,
                      style: GoogleFonts.lora(
                        color: c.ink,
                        fontSize: compact ? 21 : 24,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    SizedBox(height: compact ? 4 : 6),
                    Text(
                      subtitle,
                      style: GoogleFonts.publicSans(
                        color: c.inkSoft,
                        fontSize: compact ? 13.5 : 14.5,
                        height: 1.4,
                      ),
                    ),
                    SizedBox(height: compact ? 12 : 16),
                    // The way in, as a pill in the card's colours.
                    Container(
                      padding: compact
                          ? const EdgeInsets.fromLTRB(14, 7, 10, 7)
                          : const EdgeInsets.fromLTRB(15, 9, 11, 9),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: LinearGradient(colors: tint),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              action,
                              style: GoogleFonts.publicSans(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination as a tile, used two across.
class _Tile extends StatelessWidget {
  final AppColorScheme colors;
  final List<Color> tint;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Set closer, for a short screen.
  final bool compact;

  const _Tile({
    this.compact = false,
    required this.colors,
    required this.tint,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [tint.last.withValues(alpha: 0.85), c.border, c.border],
        ),
      ),
      padding: const EdgeInsets.all(1.3),
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(18.7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            // The tile's own height reaches its contents, so two tiles side
            // by side, made the same height, can each set their arrow at the
            // very bottom.
            fit: StackFit.passthrough,
            children: [
              _Glow(tint.last),
              _Watermark(icon: icon, color: tint.last, size: 96),
              Padding(
                padding: EdgeInsets.all(compact ? 12 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _IconBadge(
                          icon: icon,
                          tint: tint,
                          size: compact ? 38 : 48,
                        ),
                        SizedBox(height: compact ? 10 : 16),
                        Text(
                          title,
                          style: GoogleFonts.publicSans(
                            color: c.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: compact ? 4 : 6),
                        Text(
                          subtitle,
                          style: GoogleFonts.publicSans(
                            color: c.inkSoft,
                            fontSize: compact ? 12.5 : 13,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 14),
                      ],
                    ),
                    Container(
                      width: compact ? 26 : 30,
                      height: compact ? 26 : 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: c.accent, width: 1.4),
                      ),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: c.accent,
                        size: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination as a full-width row, for the lists kept behind the flag.
class _Row extends StatelessWidget {
  final AppColorScheme colors;
  final List<Color> tint;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _Row({
    required this.colors,
    required this.tint,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              _IconBadge(icon: icon, tint: tint, size: 42),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.publicSans(
                        color: c.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: GoogleFonts.publicSans(
                        color: c.inkSoft,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}
