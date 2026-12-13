import '../../../core/widgets/app_back_button.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/party_colors.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/theme/script_fonts.dart';
import '../data/election_map.dart';
import '../data/election_results.dart';
import '../data/election_seats.dart';
import 'constituency_map.dart';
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

Color seatColor(ElectionSeats book, String? party) => party == null
    ? const Color(0xFF8A9BB0)
    : partyBrandColor(
        book.parties[party]?.colors,
        fallback: party == 'IND'
            ? const Color(0xFF8A9BB0)
            : partyFallbackColor(party),
      );

Widget _logo(ElectionSeats book, String party, double size) {
  final url = book.parties[party]?.logoUrl;
  final initials = Center(
    child: FittedBox(
      child: Text(
        party,
        style: _sans(
          12,
          color: seatColor(book, party),
          weight: FontWeight.w800,
        ),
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
    child: url == null
        ? initials
        : CachedNetworkImage(imageUrl: url, errorWidget: (_, _, _) => initials),
  );
}

/// One seat: who won it, who came second, and by how much.
Future<void> showSeat(BuildContext context, ElectionSeats book, Seat seat) {
  final number = NumberFormat.decimalPattern('en_IN');
  final c = civicColors(context);
  Widget candidate(
    String heading,
    String name,
    String? party,
    int? votes,
    double? share,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: c.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: seatColor(book, party).withValues(alpha: 0.8)),
    ),
    child: Row(
      children: [
        if (party != null) ...[
          _logo(book, party, 56),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(heading, style: _sans(10.5, color: c.inkSoft)),
              Text(name, style: _sans(15, weight: FontWeight.w700)),
              if (party != null)
                Text(
                  book.parties[party]?.name ?? party,
                  style: _sans(11.5, color: c.inkSoft),
                ),
            ],
          ),
        ),
        if (votes != null || share != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (votes != null)
                Text(
                  number.format(votes),
                  style: _sans(15, weight: FontWeight.w800),
                ),
              if (share != null)
                Text('$share%', style: _sans(11.5, color: c.inkSoft)),
            ],
          ),
      ],
    ),
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: c.bg,
    builder: (sheet) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            seat.name,
            style: GoogleFonts.lora(
              color: c.ink,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            [
              trf('Seat {n}', {'n': '${seat.number}'}),
              if (seat.district != null)
                trf('{district} district', {'district': '${seat.district}'}),
              '${book.year}',
              if (seat.turnout != null)
                trf('Turnout {n}%', {'n': '${seat.turnout}'}),
            ].join(' · '),
            style: _sans(12, color: c.inkSoft),
          ),
          const SizedBox(height: 14),
          candidate(
            tr('WINNER'),
            seat.winner,
            seat.party,
            seat.votes,
            seat.share,
          ),
          if (seat.runnerUp != null)
            candidate(
              tr('RUNNER-UP'),
              seat.runnerUp!,
              seat.runnerParty,
              seat.runnerVotes,
              seat.runnerShare,
            ),
          if (seat.margin != null)
            Text(
              trf('Won by {n} votes', {'n': number.format(seat.margin)}),
              style: _sans(13, color: c.accent, weight: FontWeight.w700),
            ),
        ],
      ),
    ),
  );
}

/// Every seat of an election on the state's map, with the list pulled up over
/// it. Opened with the year's seat file, or with the results file that names
/// the latest one.
class SeatsPage extends StatefulWidget {
  final String title;
  final String? resultsUrl, seatsUrl, mapUrl;

  const SeatsPage({
    super.key,
    required this.title,
    this.resultsUrl,
    this.seatsUrl,
    this.mapUrl,
  });

  @override
  State<SeatsPage> createState() => _SeatsPageState();
}

typedef _Loaded = ({ElectionSeats book, ElectionMap? map});

class _SeatsPageState extends State<SeatsPage> {
  AppColorScheme get c => civicColors(context);

  late Future<_Loaded?> _data = _load();
  String _query = '';
  String? _party;
  int? _selected;

  Future<_Loaded?> _load() async {
    var seatsUrl = widget.seatsUrl;
    var mapUrl = widget.mapUrl;
    if (seatsUrl == null && widget.resultsUrl != null) {
      final latest = (await ElectionResult.load(
        widget.resultsUrl!,
      )).firstOrNull;
      seatsUrl = latest?.seatsUrl;
      mapUrl = latest?.mapUrl;
    }
    if (seatsUrl == null) return null;
    final book = await ElectionSeats.load(seatsUrl);
    ElectionMap? map;
    if (mapUrl != null) {
      try {
        map = await ElectionMap.load(mapUrl);
      } catch (_) {
        // The list still serves without the map.
      }
    }
    return (book: book, map: map);
  }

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
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final height in [36.0, 360.0, 76.0, 76.0])
              Container(
                height: height,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
          ],
        );
      }
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: () => setState(() {
              _data = _load();
            }),
            child: Text(
              tr('Could not load the seats. Try again'),
              style: _sans(14, color: c.accent),
            ),
          ),
        );
      }
      final data = snapshot.data;
      if (data == null) {
        return Center(
          child: Text(
            tr('No seat results yet'),
            style: _sans(14, color: c.inkSoft),
          ),
        );
      }
      return _seats(data.book, data.map);
    },
  );

  Widget _seats(ElectionSeats book, ElectionMap? map) {
    final byNumber = {for (final s in book.seats) s.number: s};
    final tally = <String, int>{};
    for (final s in book.seats) {
      tally.update(s.party ?? 'IND', (n) => n + 1, ifAbsent: () => 1);
    }
    final parties = tally.keys.toList()..sort((a, b) => tally[b]! - tally[a]!);
    final chosen = byNumber[_selected];
    return Column(
      children: [
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _chip(book, null, book.seats.length),
              for (final party in parties) _chip(book, party, tally[party]!),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, room) {
              // The list rests over the lower part, leaving the map above.
              final rest = map == null ? 1.0 : 0.34;
              return Stack(
                children: [
                  if (map != null)
                    Positioned(
                      left: 8,
                      right: 8,
                      top: 4,
                      height: room.maxHeight * (1 - rest) - 4,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            bottom: chosen == null ? 14 : 80,
                            child: ConstituencyMap(
                              map: map,
                              selected: _selected,
                              onTap: (seat) => setState(() => _selected = seat),
                              colorOf: (number) {
                                final party = byNumber[number]?.party;
                                final color = seatColor(book, party ?? 'IND');
                                return _party == null || _party == party
                                    ? color
                                    : color.withValues(alpha: 0.12);
                              },
                            ),
                          ),
                          Positioned(
                            right: 6,
                            bottom: 0,
                            child: Text(
                              map.attribution,
                              style: _sans(9, color: c.inkSoft),
                            ),
                          ),
                          if (chosen != null)
                            Positioned(
                              left: 8,
                              right: 8,
                              bottom: 16,
                              child: _picked(book, chosen),
                            ),
                        ],
                      ),
                    ),
                  DraggableScrollableSheet(
                    initialChildSize: rest,
                    minChildSize: map == null ? 1.0 : 0.16,
                    maxChildSize: 1,
                    builder: (context, scroll) => _list(book, scroll),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// A party and its seats; picking it lights its seats on the map.
  Widget _chip(ElectionSeats book, String? party, int count) {
    final on = _party == party;
    final color = party == null ? c.accent : seatColor(book, party);
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 6),
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: () => setState(() {
            _party = party;
            _selected = null;
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on
                  ? Color.alphaBlend(color.withValues(alpha: 0.35), c.surface)
                  : c.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? color : c.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${party ?? tr('All')}  $count',
                  style: _sans(12.5, weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The seat tapped on the map.
  Widget _picked(ElectionSeats book, Seat seat) => Material(
    color: Color.alphaBlend(
      seatColor(book, seat.party).withValues(alpha: 0.28),
      c.surface,
    ),
    elevation: 8,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: seatColor(book, seat.party)),
    ),
    child: InkWell(
      onTap: () => showSeat(context, book, seat),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            _logo(book, seat.party ?? 'IND', 50),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${seat.number}. ${seat.name}',
                    style: _sans(14, weight: FontWeight.w800),
                  ),
                  Text(
                    '${seat.winner} · ${seat.party ?? ''}',
                    style: _sans(12, color: c.inkSoft),
                  ),
                ],
              ),
            ),
            Text(
              tr('Details →'),
              style: _sans(12.5, color: c.accent, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _list(ElectionSeats book, ScrollController scroll) {
    final q = _query.trim().toLowerCase();
    final seats = [
      for (final s in book.seats)
        if ((_party == null || (s.party ?? 'IND') == _party) &&
            (q.isEmpty ||
                '${s.number} ${s.name} ${s.district ?? ''} ${s.winner} '
                        '${s.party ?? ''}'
                    .toLowerCase()
                    .contains(q)))
          s,
    ];
    return Material(
      color: c.surface2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: c.border),
      ),
      child: ListView.builder(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 48),
        itemCount: seats.length + 1,
        itemBuilder: (context, i) {
          if (i > 0) return _row(book, seats[i - 1]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: c.inkSoft.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              TextField(
                onChanged: (value) => setState(() => _query = value),
                style: _sans(14),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: tr('Search seat, district, winner or party'),
                  hintStyle: _sans(13, color: c.inkSoft),
                  prefixIcon: Icon(Icons.search, color: c.inkSoft),
                  filled: true,
                  fillColor: c.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 8, 0, 8),
                child: Text(
                  trf('{n} seats · {year} result', {
                    'n': '${seats.length}',
                    'year': '${book.year}',
                  }),
                  style: _sans(12, color: c.inkSoft),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// A seat: its number in the winner's colour, who won, and the two leaders'
  /// shares against each other.
  Widget _row(ElectionSeats book, Seat seat) {
    final color = seatColor(book, seat.party);
    final number = NumberFormat.decimalPattern('en_IN');
    final first = seat.votes ?? 0, second = seat.runnerVotes ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      // Its own surface, so a row scrolled away is clipped with it.
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: () => showSeat(context, book, seat),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withValues(alpha: 0.22), Colors.transparent],
                stops: const [0, 0.6],
              ),
              border: Border(left: BorderSide(color: color, width: 4)),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    _logo(book, seat.party ?? 'IND', 52),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${seat.number}. ${seat.name}',
                            style: _sans(14.5, weight: FontWeight.w800),
                          ),
                          Text(seat.winner, style: _sans(12.5)),
                          if (seat.district != null)
                            Text(
                              seat.district!,
                              style: _sans(11, color: c.inkSoft),
                            ),
                        ],
                      ),
                    ),
                    if (seat.margin != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            number.format(seat.margin),
                            style: _sans(15, weight: FontWeight.w800),
                          ),
                          Text(
                            tr('margin'),
                            style: _sans(10.5, color: c.inkSoft),
                          ),
                        ],
                      ),
                  ],
                ),
                if (first > 0 && second > 0) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Row(
                      spacing: 2,
                      children: [
                        Expanded(
                          flex: first,
                          child: ColoredBox(
                            color: color,
                            child: const SizedBox(height: 5),
                          ),
                        ),
                        Expanded(
                          flex: second,
                          child: ColoredBox(
                            color: seatColor(book, seat.runnerParty),
                            child: const SizedBox(height: 5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
