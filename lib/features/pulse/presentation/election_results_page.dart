import '../../../core/widgets/app_back_button.dart';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/party_colors.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../data/election_results.dart';
import '../data/election_seats.dart';
import 'seat_views.dart';
import '../../../core/localization/app_localizations.dart';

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

Color _colorOf(PartySeats p) =>
    partyBrandColor(p.colors, fallback: partyFallbackColor(p.code));

/// A state's past assembly elections: a year at a time, with who governed, how
/// the house was divided and what changed since the election before.
class ElectionResultsPage extends StatefulWidget {
  final String title;
  final String? url;

  const ElectionResultsPage({super.key, required this.title, this.url});

  @override
  State<ElectionResultsPage> createState() => _ElectionResultsPageState();
}

class _ElectionResultsPageState extends State<ElectionResultsPage> {
  AppColorScheme get c => civicColors(context);

  late Future<List<ElectionResult>> _results = _load();
  int _selected = 0;

  /// Each year's seat file, read once it is looked at.
  final _books = <String, Future<ElectionSeats?>>{};

  Future<ElectionSeats?> _seats(String url) =>
      _books[url] ??= ElectionSeats.load(
        url,
      ).then<ElectionSeats?>((book) => book, onError: (_) => null);

  Future<List<ElectionResult>> _load() async =>
      widget.url == null ? const [] : await ElectionResult.load(widget.url!);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: c.bg,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
            child: Row(
              children: [
                AppBackButton(),
                Expanded(
                  child: Text(
                    widget.title,
                    style: GoogleFonts.lora(
                      color: c.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    ),
  );

  Widget _body() => FutureBuilder(
    future: _results,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final height in [90.0, 170.0, 220.0])
              Container(
                height: height,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
          ],
        );
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: () => setState(() {
              _results = _load();
            }),
            child: Text(
              tr('Could not load the results. Try again'),
              style: _sans(14, color: c.accent),
            ),
          ),
        );
      }
      final results = snapshot.requireData;
      if (results.isEmpty) {
        return Center(
          child: Text(
            tr('No past results yet'),
            style: _sans(14, color: c.inkSoft),
          ),
        );
      }
      final index = _selected.clamp(0, results.length - 1);
      final result = results[index];
      final before = index + 1 < results.length ? results[index + 1] : null;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 48),
        children: [
          _years(results, index),
          const SizedBox(height: 14),
          _winner(result),
          const SizedBox(height: 14),
          _house(result),
          const SizedBox(height: 14),
          _parties(result, before),
        ],
      );
    },
  );

  Widget _card({required Widget child, Gradient? gradient, Color? edge}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.surface,
          gradient: gradient,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: edge ?? c.border),
        ),
        child: child,
      );

  static Widget _logo(PartySeats party, double size) {
    final initials = Center(
      child: FittedBox(
        child: Text(
          party.abbreviation,
          style: _sans(12, color: _colorOf(party), weight: FontWeight.w800),
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: party.logoUrl == null
          ? initials
          : CachedNetworkImage(
              imageUrl: party.logoUrl!,
              errorWidget: (_, _, _) => initials,
            ),
    );
  }

  /// One tile a year, each saying who governed: side by side they
  /// read as a trend. Four share the width; older ones are a swipe along.
  Widget _years(List<ElectionResult> results, int index) => LayoutBuilder(
    builder: (context, box) {
      // With more than four, part of the next tile shows there is more.
      final shown = results.length > 4 ? 4.35 : results.length.toDouble();
      final width = (box.maxWidth - 8 * (shown.ceil() - 1)) / shown;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final (i, r) in results.indexed)
                SizedBox(
                  width: width,
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _selected = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: i == index ? c.accentSoft : c.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: i == index ? c.accent : c.border,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${r.year}',
                              style: _sans(15, weight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            if (r.party(r.governmentParty) case final p?) ...[
                              _logo(p, 38),
                              const SizedBox(height: 4),
                              Text(
                                '${p.seats}',
                                style: _sans(12, color: c.inkSoft),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  /// The chief minister and the party that formed the government.
  Widget _winner(ElectionResult r) {
    final government = r.party(r.governmentParty);
    final color = government == null ? c.accent : _colorOf(government);
    final seats = government?.seats ?? 0;
    final largest = r.party(r.largestParty);
    final person = ColoredBox(
      color: c.border,
      child: Icon(Icons.person_rounded, size: 56, color: c.inkSoft),
    );
    return _card(
      edge: color.withValues(alpha: 0.8),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(color.withValues(alpha: 0.4), c.surface),
          c.surface,
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 108,
              height: 136,
              child: r.photoUrl == null
                  ? person
                  : CachedNetworkImage(
                      imageUrl: r.photoUrl!,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorWidget: (_, _, _) => person,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('CHIEF MINISTER'),
                  style: _sans(10.5, color: c.inkSoft),
                ),
                Text(
                  r.chiefMinister,
                  style: GoogleFonts.lora(
                    color: c.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                if (government != null)
                  Row(
                    children: [
                      _logo(government, 44),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(government.name, style: _sans(12.5)),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    text: '$seats',
                    style: _sans(26, weight: FontWeight.w800),
                    children: [
                      TextSpan(
                        text:
                            ' ${trf('of {n} seats', {'n': '${r.totalSeats}'})}',
                        style: _sans(12.5, color: c.inkSoft),
                      ),
                    ],
                  ),
                ),
                Text(
                  seats >= r.majority
                      ? tr('Majority on its own')
                      : largest != null && largest.code != r.governmentParty
                      ? trf(
                          'Formed government with allies; {party} won most ({n})',
                          {
                            'party': largest.abbreviation,
                            'n': '${largest.seats}',
                          },
                        )
                      : trf('{n} short of a majority on its own', {
                          'n': '${r.majority - seats}',
                        }),
                  style: _sans(
                    11.5,
                    color: seats >= r.majority ? c.verified : c.highlight,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The assembly as a half circle, a dot to a seat. With the year's seat file
  /// each dot is a constituency, and a tap on it opens that seat.
  Widget _house(ElectionResult r) => _card(
    child: FutureBuilder(
      future: r.seatsUrl == null ? null : _seats(r.seatsUrl!),
      builder: (context, snapshot) {
        final book = snapshot.data?.year == r.year ? snapshot.data : null;
        // The dots run party by party, in the order of the list below.
        final order = [for (final p in r.parties) p.abbreviation];
        int place(Seat s) {
          final i = order.indexOf(s.party ?? '');
          return i < 0 ? order.length : i;
        }

        final seats = book == null
            ? const <Seat>[]
            : ([...book.seats]..sort(
                (a, b) => place(a) != place(b)
                    ? place(a) - place(b)
                    : (a.party ?? '') != (b.party ?? '')
                    ? (a.party ?? '').compareTo(b.party ?? '')
                    : a.number - b.number,
              ));
        final colors = book == null
            ? [
                for (final p in r.parties)
                  for (var i = 0; i < p.seats; i++) _colorOf(p),
              ]
            : [for (final s in seats) seatColor(book, s.party)];
        final painter = _HousePainter(r.totalSeats, colors);
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('The House'),
                    style: _sans(15, weight: FontWeight.w800),
                  ),
                ),
                Text(
                  trf('{n} for a majority', {'n': '${r.majority}'}),
                  style: _sans(12, color: c.inkSoft),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(
              label: [
                for (final p in r.parties.where((p) => p.seats > 0))
                  '${p.abbreviation} ${p.seats}',
              ].join(', '),
              child: AspectRatio(
                aspectRatio: 1.9,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: book == null
                        ? null
                        : (tap) {
                            final i = painter.seatAt(
                              tap.localPosition,
                              box.biggest,
                            );
                            if (i != null && i < seats.length) {
                              showSeat(context, book, seats[i]);
                            }
                          },
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Positioned.fill(child: CustomPaint(painter: painter)),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${r.totalSeats}',
                              style: _sans(24, weight: FontWeight.w800),
                            ),
                            Text(
                              tr('seats'),
                              style: _sans(11, color: c.inkSoft),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (book != null) ...[
              const SizedBox(height: 10),
              Text(
                tr('Tap a dot to see its seat'),
                style: _sans(11, color: c.inkSoft),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SeatsPage(
                      title: widget.title,
                      seatsUrl: r.seatsUrl,
                      mapUrl: r.mapUrl,
                    ),
                  ),
                ),
                child: Text(
                  trf('See all {n} seats →', {'n': '${book.seats.length}'}),
                  style: _sans(13, color: c.accent, weight: FontWeight.w700),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );

  /// Each party's seats, share of the house and change since the time before.
  Widget _parties(ElectionResult r, ElectionResult? before) {
    final counted = r.parties.fold(0, (sum, p) => sum + p.seats);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Party by party'), style: _sans(15, weight: FontWeight.w800)),
          if (before != null)
            Text(
              trf('Change is against {year}', {'year': '${before.year}'}),
              style: _sans(11.5, color: c.inkSoft),
            ),
          const SizedBox(height: 12),
          for (final p in r.parties.where((p) => p.seats > 0))
            _row(p, r.totalSeats, before?.party(p.code)?.seats),
          if (r.totalSeats > counted)
            Text(
              trf('Others and independents: {n}', {
                'n': '${r.totalSeats - counted}',
              }),
              style: _sans(12, color: c.inkSoft),
            ),
        ],
      ),
    );
  }

  Widget _row(PartySeats p, int total, int? earlier) {
    final change = earlier == null ? null : p.seats - earlier;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          _logo(p, 46),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.abbreviation,
                        style: _sans(13.5, weight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      trf('{n}% of seats', {
                        'n': '${(p.seats * 100 / total).round()}',
                      }),
                      style: _sans(11, color: c.inkSoft),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: p.seats / total,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(4),
                  color: _colorOf(p),
                  backgroundColor: c.border,
                ),
              ],
            ),
          ),
          SizedBox(
            width: 52,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${p.seats}', style: _sans(17, weight: FontWeight.w800)),
                if (change != null && change != 0)
                  Text(
                    '${change > 0 ? '▲' : '▼'} ${change.abs()}',
                    style: _sans(
                      11,
                      color: change > 0 ? c.verified : c.falseColor,
                      weight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Seats as dots on rings of a half circle, coloured from left to right; the
/// ones no listed party holds are left grey.
class _HousePainter extends CustomPainter {
  final int total;
  final List<Color> colors;

  const _HousePainter(this.total, this.colors);

  /// Where each dot sits, left to right, and how big the dots are.
  (List<Offset>, double) layout(Size size) {
    final rings = total > 200
        ? 10
        : total > 80
        ? 6
        : 4;
    final outer = math.min(size.width / 2, size.height) - 6;
    final radii = [
      for (var i = 0; i < rings; i++) outer * (0.45 + 0.55 * i / (rings - 1)),
    ];
    // Longer rings hold more seats.
    final length = radii.fold(0.0, (a, b) => a + b);
    final counts = [for (final r in radii) (total * r / length).floor()];
    for (
      var i = rings - 1, left = total - counts.fold(0, (a, b) => a + b);
      left > 0;
      left--, i = (i - 1) % rings
    ) {
      counts[i]++;
    }
    final seats = [
      for (var i = 0; i < rings; i++)
        for (var j = 0; j < counts[i]; j++)
          (angle: math.pi - math.pi * (j + 0.5) / counts[i], radius: radii[i]),
    ]..sort((a, b) => b.angle.compareTo(a.angle));
    final dot = math.min(
      outer * 0.55 / (rings - 1) * 0.42,
      math.pi * outer / counts.last * 0.42,
    );
    final centre = Offset(size.width / 2, size.height - 4);
    return (
      [
        for (final seat in seats)
          centre +
              Offset(math.cos(seat.angle), -math.sin(seat.angle)) * seat.radius,
      ],
      dot,
    );
  }

  /// The dot under a finger, which is far wider than a dot.
  int? seatAt(Offset point, Size size) {
    final (dots, radius) = layout(size);
    int? best;
    var nearest = math.max(radius * 3, 14.0);
    for (final (i, dot) in dots.indexed) {
      final away = (dot - point).distance;
      if (away < nearest) {
        nearest = away;
        best = i;
      }
    }
    return best;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (dots, radius) = layout(size);
    for (final (i, dot) in dots.indexed) {
      canvas.drawCircle(
        dot,
        radius,
        Paint()
          ..color = i < colors.length ? colors[i] : const Color(0xFF4A6072),
      );
    }
  }

  @override
  bool shouldRepaint(_HousePainter old) =>
      old.total != total ||
      old.colors.length != colors.length ||
      !identical(old.colors, colors);
}
