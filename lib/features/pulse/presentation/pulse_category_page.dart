import 'pulse_photo.dart';
import '../../../core/widgets/app_back_button.dart';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../data/pulse_event.dart';
import 'pulse_event_pages.dart';

TextStyle _sans(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w500,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: 1.3,
);

TextStyle _serif(double size) =>
    GoogleFonts.lora(fontSize: size, fontWeight: FontWeight.w700, height: 1.2);

/// What each topic circle holds, and what its page says when it holds nothing.
const _categories = <String, (String, String)>{
  'Elections': (
    'States and bodies heading to the vote.',
    'No elections are listed yet.',
  ),
  'Upcoming': (
    'What is next on the calendar.',
    'Nothing is on the calendar yet.',
  ),
  'Ongoing': (
    'Under way right now.',
    'Nothing is under way today. See Upcoming for what is next.',
  ),
  'Results': (
    'Finished, and what came of it.',
    'No results yet. Events appear here once they end.',
  ),
  'Summits': ('Where leaders meet.', 'No summits are listed yet.'),
  'Reports': ('Longer reads on the big events.', 'Reports are coming soon.'),
};

bool _belongs(String category, PulseEvent e) => switch (category) {
  'Elections' => e.type?.endsWith('Election') ?? false,
  'Upcoming' => e.status == 'Upcoming',
  'Ongoing' => const ['Ongoing', 'Extended', 'Suspended'].contains(e.status),
  'Results' => e.status == 'Ended',
  'Summits' => e.type == 'Summit',
  _ => false,
};

/// One topic's page: its name and colour, and a card for each of its events.
class PulseCategoryPage extends StatelessWidget {
  final String category;
  final IconData icon;
  final Color color;
  final List<PulseEvent> events;

  const PulseCategoryPage({
    super.key,
    required this.category,
    required this.icon,
    required this.color,
    required this.events,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final (tagline, empty) = _categories[category] ?? ('', 'Coming soon.');
    final mine = [
      for (final e in events)
        if (_belongs(category, e)) e,
    ];
    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _header(context, tagline, mine.length)),
          if (mine.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: _nothing(c, empty))
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                14,
                14,
                14,
                MediaQuery.viewPaddingOf(context).bottom + 20,
              ),
              sliver: SliverList.separated(
                itemCount: mine.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, i) => _card(context, mine[i]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, String tagline, int count) {
    final c = civicColors(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color.alphaBlend(color.withValues(alpha: 0.45), c.bg), c.bg],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -22,
            child: Icon(icon, size: 150, color: color.withValues(alpha: 0.16)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              MediaQuery.viewPaddingOf(context).top + 6,
              18,
              18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppBackButton(),
                const SizedBox(height: 14),
                Container(width: 28, height: 3, color: color),
                const SizedBox(height: 6),
                Text(category, style: _sans(30, weight: FontWeight.w800)),
                Text(
                  tagline,
                  style: _sans(14.5, color: c.inkSoft).copyWith(height: 1.5),
                ),
                if (count > 0) ...[
                  const SizedBox(height: 10),
                  _chip(c, count == 1 ? '1 event' : '$count events'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(AppColorScheme c, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: c.bg.withValues(alpha: 0.75),
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(text, style: _sans(12, weight: FontWeight.w700)),
  );

  Widget _nothing(AppColorScheme c, String message) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 56, color: color.withValues(alpha: 0.7)),
        const SizedBox(height: 14),
        Text(
          message,
          textAlign: TextAlign.center,
          style: _sans(15.5, color: c.inkSoft).copyWith(height: 1.55),
        ),
      ],
    ),
  );

  Widget _card(BuildContext context, PulseEvent event) {
    final c = civicColors(context);
    final fallback = event.fallbackImage;
    final url = event.imageUrl;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 14),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => openPulseEvent(context, event),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    url == null
                        ? Image.asset(fallback, fit: BoxFit.cover)
                        : PulsePhoto(
                            imageUrl: url,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) =>
                                Image.asset(fallback, fit: BoxFit.cover),
                          ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [c.surface.withValues(alpha: 0), c.surface],
                          stops: [0.4, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: _chip(c, event.status),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(event.title, style: _serif(21).copyWith(height: 1.2)),
                    if (event.tagline case final line?) ...[
                      const SizedBox(height: 4),
                      Text(
                        line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          14.5,
                          color: c.inkSoft,
                        ).copyWith(height: 1.5),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(Icons.event_rounded, size: 15, color: color),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            '${event.when} · ${event.developments} updates',
                            style: _sans(13.5, weight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          'Open →',
                          style: _sans(
                            13.5,
                            color: color,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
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
