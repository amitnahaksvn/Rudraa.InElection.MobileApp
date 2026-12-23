import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../data/pulse_event.dart';
import 'election_outlook_pages.dart';
import 'major_events_page.dart';
import 'pulse_editorial_theme.dart';
import 'pulse_event_pages.dart';

/// A crisp, magazine-style "60-Second Pulse Brief" that distills all live and
/// upcoming Pulse topics into scannable 1-line takeaways and key figures so
/// readers immediately see what matters and tap into any full Pulse dossier.
class PulseBriefPage extends StatefulWidget {
  final List<PulseEvent>? initialEvents;

  const PulseBriefPage({super.key, this.initialEvents});

  @override
  State<PulseBriefPage> createState() => _PulseBriefPageState();
}

class _PulseBriefPageState extends State<PulseBriefPage> {
  List<PulseEvent> _events = const [];
  bool _loading = false;
  String _filter = 'All';

  @override
  void initState() {
    super.initState();
    if (widget.initialEvents != null && widget.initialEvents!.isNotEmpty) {
      _events = widget.initialEvents!;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final loaded = await PulseEvent.load();
      if (mounted) {
        setState(() {
          _events = loaded.isNotEmpty ? loaded : _curatedFallback;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _events = _curatedFallback;
          _loading = false;
        });
      }
    }
  }

  bool _isLive(PulseEvent e) {
    final s = e.status.toLowerCase();
    return s == 'ongoing' || s == 'extended' || s == 'suspended';
  }

  List<PulseEvent> get _filtered => switch (_filter) {
    'Live' => [
      for (final e in _events)
        if (_isLive(e)) e,
    ],
    'Upcoming' => [
      for (final e in _events)
        if (e.status == 'Upcoming') e,
    ],
    'Ended' => [
      for (final e in _events)
        if (e.status == 'Ended') e,
    ],
    _ => _events,
  };

  /// Pulls a compact hero stat badge (e.g. "403 Seats" or "₹53.5 L cr") when
  /// available, keeping cards scannable without clutter.
  String? _keyFigure(PulseEvent e) {
    if (e.seats != null) return trf('{n} Seats', {'n': '${e.seats}'});
    final raw = e.details['highlights'];
    if (raw is List && raw.isNotEmpty) {
      final first = raw.first;
      if (first is Map && first['value'] != null) {
        final val = '${first['value']}'.trim();
        final lbl = '${first['label'] ?? ''}'.trim();
        if (val.isNotEmpty) {
          return lbl.isEmpty ? val : '$val · $lbl';
        }
      }
    }
    return e.when.isNotEmpty ? e.when : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final pad = MediaQuery.viewPaddingOf(context);
    final liveCount = _events.where(_isLive).length;
    final upCount = _events.where((e) => e.status == 'Upcoming').length;
    final shown = _filtered;

    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, pad.top + 10, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppBackButton(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('THE PULSE DIGEST').toUpperCase(),
                              style: pulseEdSans(
                                10.5,
                                color: c.accent,
                                weight: FontWeight.w800,
                                letterSpacing: 1.4,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tr('60-Second Brief'),
                              style: pulseEdSerif(26, color: c.ink),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr(
                      'Every major story Rudraa is tracking — distilled to what matters right now.',
                    ),
                    style: pulseEdSans(13.5, color: c.inkSoft, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  // Compact live summary counters
                  Row(
                    children: [
                      pulseEdStatusPill(
                        '$liveCount ${tr('Live')}',
                        color: const Color(0xFFE53935),
                      ),
                      const SizedBox(width: 8),
                      pulseEdStatusPill(
                        '$upCount ${tr('Upcoming')}',
                        color: c.highlight,
                        dot: false,
                      ),
                      const Spacer(),
                      Text(
                        '${_events.length} ${tr('topics')}',
                        style: pulseEdSans(
                          12,
                          color: c.inkSoft,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Filter chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final f in const [
                          'All',
                          'Live',
                          'Upcoming',
                          'Ended',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _filterPill(f),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (shown.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  tr('No topics in this view yet.'),
                  style: pulseEdSans(14, color: c.inkSoft),
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, pad.bottom + 24),
              sliver: SliverList.separated(
                itemCount: shown.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  if (i == shown.length) return _exploreFooter(context);
                  return _digestRow(context, shown[i]);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _filterPill(String label) {
    final c = civicColors(context);
    final selected = _filter == label;
    return Material(
      color: selected ? c.accent : c.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? c.accent : c.border),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => setState(() => _filter = label),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            tr(label),
            style: pulseEdSans(
              12.5,
              color: selected ? c.onAccent : c.ink,
              weight: FontWeight.w700,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }

  Widget _digestRow(BuildContext context, PulseEvent e) {
    final c = civicColors(context);
    final theme = PulseTheme.of(context, e);
    final live = _isLive(e);
    final figure = _keyFigure(e);
    final summary = PulseEditorialFallback.oneLineFor(e);

    return pulseEdCard(
      context,
      leftAccent: theme.accent,
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: () => openPulseEvent(context, e),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(theme.icon, size: 14, color: theme.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  theme.kicker,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: pulseEdSans(
                    10.5,
                    color: theme.accent,
                    weight: FontWeight.w800,
                    letterSpacing: 0.7,
                    height: 1.1,
                  ),
                ),
              ),
              if (live)
                pulseEdStatusPill(tr('Live'), color: const Color(0xFFE53935))
              else if (e.status == 'Ended')
                Text(
                  tr('Ended').toUpperCase(),
                  style: pulseEdSans(
                    10.5,
                    color: c.inkFaint,
                    weight: FontWeight.w700,
                  ),
                )
              else if (e.when.isNotEmpty)
                Text(
                  e.when,
                  style: pulseEdSans(
                    11,
                    color: c.inkSoft,
                    weight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  e.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: pulseEdSerif(17.5, color: c.ink, height: 1.18),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: c.inkFaint,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: pulseEdSans(13, color: c.inkSoft, height: 1.38),
          ),
          if (figure != null && figure.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: theme.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                figure,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: pulseEdSans(
                  11.5,
                  color: theme.accent,
                  weight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _exploreFooter(BuildContext context) {
    final c = civicColors(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            child: pulseEdCard(
              context,
              padding: const EdgeInsets.all(12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MajorEventsPage(),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.public_rounded, color: c.accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('Major Events'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        13,
                        color: c.ink,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: pulseEdCard(
              context,
              padding: const EdgeInsets.all(12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const ManifestosPage(title: 'Party manifestos'),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.description_rounded, color: c.highlight, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('Party Manifestos'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: pulseEdSans(
                        13,
                        color: c.ink,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Curated offline fallback so the 60-Second Brief never opens to a blank page.
const _curatedFallback = <PulseEvent>[
  PulseEvent(
    incidentId: '6afb6744dd6f0ff7c88a096c',
    name: 'G20 Summit 2026',
    status: 'Ongoing',
    type: 'Summit',
    tagline:
        'World leaders meet in Miami, with India–US trade and global growth in focus.',
    actualStartDate: '2026-12-13',
    actualEndDate: '2026-12-15',
  ),
  PulseEvent(
    incidentId: '6afa8117dd6f0ff7c8899427',
    name: 'Union Budget 2027',
    status: 'Upcoming',
    type: 'UnionBudget',
    tagline:
        'Tax proposals, capex push, and India’s fiscal roadmap for 2027–28.',
    expectedDate: '2027-02-01',
    details: {
      'highlights': [
        {'icon': 'coins', 'value': '₹53.5 L cr', 'label': '2026–27 spending'},
      ],
    },
  ),
  PulseEvent(
    incidentId: '6aa6ab90ae38b6b1a37bce07',
    name: 'Uttar Pradesh Assembly Election 2027',
    status: 'Upcoming',
    type: 'StateElection',
    tagline: 'India’s biggest state chooses its next government.',
    expectedDate: '2027-02',
    seats: 403,
  ),
  PulseEvent(
    incidentId: '6afb1b20dd6f0ff7c889e82e',
    name: 'US–Iran Conflict',
    status: 'Ongoing',
    type: 'Conflict',
    tagline:
        'Shipping through the Strait of Hormuz disrupted amid blockade and 7-point demands.',
  ),
  PulseEvent(
    incidentId: '6ad5629b451965f7aeefa375',
    name: 'Sabarimala Season 2026',
    status: 'Ongoing',
    type: 'Festival',
    tagline:
        'Mandala–Makaravilakku pilgrimage season at the Lord Ayyappa shrine.',
    actualStartDate: '2026-11-16',
    actualEndDate: '2027-01-20',
  ),
  PulseEvent(
    incidentId: '6af3eb589f13e75fcaf2771f',
    name: 'IPL 2027',
    status: 'Upcoming',
    type: 'Sports',
    tagline:
        '10 franchises, 66 open auction slots, and marquee roster shake-ups.',
    expectedDate: '2027-03',
  ),
];
