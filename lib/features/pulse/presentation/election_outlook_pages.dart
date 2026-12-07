import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/party_colors.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../news/presentation/pages/article_web_page.dart';
import '../data/election_outlook.dart';
import '../data/election_results.dart';

TextStyle _sans(
  double size, {
  required Color color,
  FontWeight weight = FontWeight.w500,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: 1.4,
);

/// The colour readers know a party or alliance by.
Color _partyColor(String name) => switch (name) {
  'BJP' || 'NDA' => const Color(0xFFFF8C1A),
  'Congress' || 'INDIA' => const Color(0xFF2D7FF9),
  'Samajwadi Party' || 'SP + Congress' => const Color(0xFFE03B3B),
  'AAP' || 'Aam Aadmi Party' => const Color(0xFF0E8A86),
  'SAD' || 'Shiromani Akali Dal' => const Color(0xFF1F3A93),
  'BSP' => const Color(0xFF8B5CF6),
  'Others' => const Color(0xFF7A8699),
  _ => partyFallbackColor(name),
};

/// The parties' logos, which the state's past results already carry.
Future<Map<String, String>> _partyLogos(String? url) async {
  if (url == null) return const {};
  try {
    final results = await ElectionResult.load(url);
    return {
      for (final r in results.reversed)
        for (final p in r.parties)
          if (p.logoUrl case final logo?) ...{
            p.abbreviation: logo,
            p.name: logo,
          },
    };
  } catch (_) {
    // The pages read as well with initials.
    return const {};
  }
}

/// The parties' manifestos for the coming election, set to be read.
class ManifestosPage extends StatefulWidget {
  final String title;
  final String? url;

  const ManifestosPage({super.key, required this.title, this.url});

  @override
  State<ManifestosPage> createState() => _ManifestosPageState();
}

class _ManifestosPageState extends State<ManifestosPage> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) => _OutlookPage(
    title: widget.title,
    url: widget.url,
    action: (context, c, outlook) {
      final m = _chosen(outlook);
      return m?.pdf == null ? null : _link(context, c, 'PDF', m!.pdf!, m.party);
    },
    sections: _sections,
  );

  Manifesto? _chosen(ElectionOutlook outlook) => outlook.manifestos.isEmpty
      ? null
      : outlook.manifestos[_selected.clamp(0, outlook.manifestos.length - 1)];

  /// One heading for each topic, so a chip can bring it into view.
  final Map<String, GlobalKey> _headings = {};

  List<Widget> _sections(
    BuildContext context,
    AppColorScheme c,
    ElectionOutlook outlook,
    Map<String, String> logos,
  ) {
    final all = outlook.manifestos;
    final m = _chosen(outlook);
    if (m == null) {
      return [
        _nothing(
          c,
          Icons.description_outlined,
          'No manifestos yet',
          'Parties usually release them in the weeks before voting. They will '
              'appear here.',
        ),
      ];
    }
    return [
      if (all.length > 1) ...[
        _tiles(
          c,
          count: all.length,
          selected: all.indexOf(m),
          onTap: (i) => setState(() {
            _selected = i;
            _headings.clear();
          }),
          tile: (i) => [
            _PartyMark(all[i].party, logos, 40),
            const SizedBox(height: 7),
            Text(
              all[i].party,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: _sans(11.5, color: c.ink, weight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      ..._reading(context, c, m, logos),
    ];
  }

  /// The manifesto set as an article: no boxes, and close enough set that a
  /// screen holds several topics.
  List<Widget> _reading(
    BuildContext context,
    AppColorScheme c,
    Manifesto m,
    Map<String, String> logos,
  ) {
    Widget heading(String text, {Key? key}) => Padding(
      key: key,
      padding: const EdgeInsets.only(top: 16, bottom: 2),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: GoogleFonts.lora(
            color: c.ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
      ),
    );
    Widget line(String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 14,
            child: Text('•', style: _sans(13.5, color: c.accent)),
          ),
          Expanded(
            child: Text(
              text,
              style: _sans(13.5, color: c.ink).copyWith(height: 1.35),
            ),
          ),
        ],
      ),
    );

    return [
      Row(
        children: [
          _PartyMark(m.party, logos, 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.party,
                  style: GoogleFonts.lora(
                    color: c.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                Text(
                  [m.kind, ?m.releasedOn].join(' · '),
                  style: _sans(12, color: c.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
      if (m.summary case final summary?)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            summary,
            style: _sans(13.5, color: c.inkSoft).copyWith(height: 1.4),
          ),
        ),
      if (m.note case final note?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            note,
            style: _sans(12.5, color: c.highlight, weight: FontWeight.w700),
          ),
        ),
      if (m.sections.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            // Out to the screen's edges, past the text's margin.
            clipBehavior: Clip.none,
            child: Row(
              spacing: 6,
              children: [
                for (final section in m.sections)
                  ActionChip(
                    label: Text(section.title),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: c.surface,
                    side: BorderSide(color: c.border),
                    labelStyle: _sans(
                      12,
                      color: c.ink,
                      weight: FontWeight.w700,
                    ),
                    onPressed: () {
                      final at = _headings[section.title]?.currentContext;
                      if (at != null) {
                        Scrollable.ensureVisible(
                          at,
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      // The topics hold every promise; the short list would only repeat them.
      if (m.sections.isEmpty) ...[
        heading('Key promises'),
        for (final point in m.points) line(point),
      ],
      for (final section in m.sections) ...[
        heading(
          section.title,
          key: _headings.putIfAbsent(section.title, GlobalKey.new),
        ),
        for (final point in section.points) line(point),
      ],
      const SizedBox(height: 16),
      Divider(height: 1, color: c.border),
      Wrap(
        spacing: 20,
        children: [
          if (m.pdf case final link?)
            _link(context, c, 'Full manifesto (PDF)', link, m.party),
          if (m.website case final link?)
            _link(context, c, 'Party website', link, m.party),
          if (m.url case final link?)
            _link(context, c, 'News report', link, m.party),
        ],
      ),
      Text(
        'A summary of what the party says it will do. It is not an '
        'endorsement.',
        style: _sans(12, color: c.inkSoft),
      ),
    ];
  }
}

/// A row of choices, as the past results show their years. Three share the
/// width, and part of a fourth shows there is more.
Widget _tiles(
  AppColorScheme c, {
  required int count,
  required int selected,
  required ValueChanged<int> onTap,
  required List<Widget> Function(int) tile,
}) => LayoutBuilder(
  builder: (context, box) {
    final shown = count > 3 ? 3.35 : count.clamp(2, 3).toDouble();
    final width = (box.maxWidth - 8 * (shown.ceil() - 1)) / shown;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(
                width: width,
                child: Semantics(
                  button: true,
                  selected: i == selected,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
                      decoration: BoxDecoration(
                        color: i == selected ? c.accentSoft : c.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: i == selected ? c.accent : c.border,
                        ),
                      ),
                      child: Column(children: tile(i)),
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

/// What the polls say: opinion polls before the vote, exit polls after it.
class PollsPage extends StatefulWidget {
  final String title;
  final String? url;

  const PollsPage({super.key, required this.title, this.url});

  @override
  State<PollsPage> createState() => _PollsPageState();
}

class _PollsPageState extends State<PollsPage> {
  @override
  Widget build(BuildContext context) => _OutlookPage(
    title: widget.title,
    url: widget.url,
    sections: (context, c, outlook, logos) => [
      if (outlook.before.isEmpty) ...[
        _heading(c, 'Before the vote', 'Opinion polls'),
        _nothing(
          c,
          Icons.poll_outlined,
          'No opinion polls yet',
          'Published surveys will appear here with the agency and date.',
        ),
      ] else
        _ByProvider(outlook.before, 'OPINION POLL', logos),
      _heading(c, 'After the vote', 'Exit polls'),
      if (outlook.after.isEmpty)
        _nothing(
          c,
          Icons.how_to_vote_outlined,
          'No exit polls yet',
          'The law allows them to be published only after the last phase of '
              'voting has closed.',
        )
      else
        _ByProvider(outlook.after, 'EXIT POLL', logos),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          'Polls are estimates by the providers named, not results. They often '
          'disagree and can be wrong.',
          style: _sans(12, color: c.inkSoft),
        ),
      ),
    ],
  );
}

String _range(PollSeats s) =>
    s.low == s.high ? '${s.low}' : '${s.low}–${s.high}';

/// Largest first, with "Others" always at the foot.
List<PollSeats> _ranked(Poll poll) => [...poll.seats]
  ..sort((a, b) {
    if ((a.party == 'Others') != (b.party == 'Others')) {
      return a.party == 'Others' ? 1 : -1;
    }
    return (b.low + b.high).compareTo(a.low + a.high);
  });

/// A tile for each provider, the chosen one in full, then all side by side:
/// the same shape as the past results, a poll in place of a year.
class _ByProvider extends StatefulWidget {
  final List<Poll> polls;
  final String kind;
  final Map<String, String> logos;

  const _ByProvider(this.polls, this.kind, this.logos);

  @override
  State<_ByProvider> createState() => _ByProviderState();
}

class _ByProviderState extends State<_ByProvider> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final logos = widget.logos;
    final index = _selected.clamp(0, widget.polls.length - 1);
    final poll = widget.polls[index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _providers(c, index),
        const SizedBox(height: 14),
        _lead(c, poll, logos),
        _parties(context, c, poll, logos),
        if (widget.polls.length > 1) _compare(c, index),
      ],
    );
  }

  Widget _providers(AppColorScheme c, int index) => _tiles(
    c,
    count: widget.polls.length,
    selected: index,
    onTap: (i) => setState(() => _selected = i),
    tile: (i) {
      final p = widget.polls[i];
      return [
        _ProviderLogo(p.agency),
        const SizedBox(height: 7),
        Text(
          p.agency,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: _sans(11.5, color: c.ink, weight: FontWeight.w700),
        ),
        if (p.publishedOn case final date?)
          Text(
            date.replaceFirst(RegExp(r' \d{4}$'), ''),
            style: _sans(11, color: c.inkSoft),
          ),
      ];
    },
  );

  /// What the poll comes to: who leads, and whether that is enough.
  Widget _lead(AppColorScheme c, Poll poll, Map<String, String> logos) {
    final seats = _ranked(poll);
    if (seats.isEmpty) return const SizedBox.shrink();
    final lead = seats.first;
    // Nobody is "ahead" when the next range reaches into the leader's.
    final close = seats.length > 1 && seats[1].high >= lead.low;
    final majority = poll.house == null ? null : poll.house! ~/ 2 + 1;
    final color = close ? c.inkFaint : _partyColor(lead.party);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.8)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(color.withValues(alpha: 0.3), c.surface),
            c.surface,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.kind, style: _sans(10.5, color: c.inkSoft)),
          const SizedBox(height: 2),
          Text(
            close ? 'Too close to call' : '${lead.party} ahead',
            style: GoogleFonts.lora(
              color: c.ink,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final s in close ? seats.take(2) : [lead])
                Expanded(
                  child: Row(
                    children: [
                      _PartyMark(s.party, logos, 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              child: Text(
                                _range(s),
                                style: _sans(
                                  close ? 21 : 26,
                                  color: c.ink,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              close || poll.house == null
                                  ? s.party
                                  : 'of ${poll.house} seats',
                              style: _sans(12, color: c.inkSoft),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (majority != null) ...[
            const SizedBox(height: 10),
            Text(
              close
                  ? 'The two ranges overlap'
                  : lead.low >= majority
                  ? 'Above the majority mark'
                  : lead.high < majority
                  ? 'Short of a majority'
                  : 'A majority is possible, not certain',
              style: _sans(
                12,
                color: !close && lead.low >= majority
                    ? c.verified
                    : c.highlight,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _parties(
    BuildContext context,
    AppColorScheme c,
    Poll poll,
    Map<String, String> logos,
  ) {
    final seats = _ranked(poll);
    final house = poll.house ?? seats.fold<int>(1, (sum, s) => sum + s.high);
    final majority = poll.house == null ? null : house ~/ 2 + 1;
    return _card(c, [
      Row(
        children: [
          Expanded(
            child: Text(
              'Party by party',
              style: _sans(15, color: c.ink, weight: FontWeight.w800),
            ),
          ),
          if (majority != null)
            Text(
              '$majority for a majority',
              style: _sans(12, color: c.inkSoft),
            ),
        ],
      ),
      for (final s in seats)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            children: [
              _PartyMark(s.party, logos, 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.party,
                            style: _sans(
                              13.5,
                              color: c.ink,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          _range(s),
                          style: _sans(
                            16,
                            color: c.ink,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _bar(c, s, house, majority),
                  ],
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 14),
      Divider(height: 1, color: c.border),
      const SizedBox(height: 10),
      Text(
        [
          ?poll.publishedOn,
          if (poll.sample case final n?) '$n people asked',
        ].join(' · '),
        style: _sans(12, color: c.inkSoft, weight: FontWeight.w700),
      ),
      if (poll.note case final note?)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(note, style: _sans(12, color: c.inkSoft)),
        ),
      if (poll.url case final link?)
        _link(context, c, 'See the source', link, poll.agency),
    ]);
  }

  /// Solid to the low figure, faint on to the high one, with the majority
  /// marked across it.
  Widget _bar(AppColorScheme c, PollSeats s, int house, int? majority) =>
      SizedBox(
        height: 10,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                width: double.infinity,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: c.surface2)),
                    for (final (seats, alpha) in [(s.high, 0.4), (s.low, 1.0)])
                      FractionallySizedBox(
                        widthFactor: (seats / house).clamp(0, 1),
                        heightFactor: 1,
                        child: ColoredBox(
                          color: _partyColor(s.party).withValues(alpha: alpha),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (majority != null)
              Align(
                alignment: Alignment(majority / house * 2 - 1, 0),
                child: Container(width: 1.5, height: 10, color: c.inkSoft),
              ),
          ],
        ),
      );

  /// Every provider's house as one bar, so their differences show at a glance.
  Widget _compare(AppColorScheme c, int index) => _card(c, [
    Text(
      'Providers compared',
      style: _sans(15, color: c.ink, weight: FontWeight.w800),
    ),
    Text('Tap one to see it above', style: _sans(12, color: c.inkSoft)),
    for (final (i, p) in widget.polls.indexed)
      InkWell(
        onTap: () => setState(() => _selected = i),
        child: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                p.agency,
                style: _sans(
                  13,
                  color: i == index ? c.accent : c.ink,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(height: 10, child: _house(c, p)),
              ),
              const SizedBox(height: 4),
              Text(
                _ranked(
                  p,
                ).take(3).map((s) => '${s.party} ${_range(s)}').join('  ·  '),
                style: _sans(11.5, color: c.inkSoft),
              ),
            ],
          ),
        ),
      ),
  ]);

  /// The middle of each range, side by side.
  Widget _house(AppColorScheme c, Poll poll) {
    final seats = _ranked(poll);
    final total = seats.fold<int>(0, (sum, s) => sum + s.low + s.high);
    final empty = (poll.house ?? 0) * 2 - total;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in seats)
          if (s.low + s.high > 0)
            Expanded(
              flex: s.low + s.high,
              child: ColoredBox(color: _partyColor(s.party)),
            ),
        if (empty > 0)
          Expanded(
            flex: empty,
            child: ColoredBox(color: c.surface2),
          ),
      ],
    );
  }
}

/// A party's logo, or its name's first letters on its colour for an alliance
/// or a party without one.
class _PartyMark extends StatelessWidget {
  final String party;
  final Map<String, String> logos;
  final double size;

  const _PartyMark(this.party, this.logos, this.size);

  @override
  Widget build(BuildContext context) {
    final color = _partyColor(party);
    final initials = ColoredBox(
      color: color,
      child: Center(
        child: Text(
          party.length <= 4
              ? party
              : party.contains('+')
              ? party.split(' ').first
              : party
                    .split(' ')
                    .where((w) => w.isNotEmpty)
                    .take(3)
                    .map((w) => w[0].toUpperCase())
                    .join(),
          textScaler: TextScaler.noScaling,
          style: _sans(
            size * 0.28,
            color: onBrandColor(color),
            weight: FontWeight.w800,
          ),
        ),
      ),
    );
    final logo = logos[party == 'Congress' ? 'INC' : party];
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: logo == null
          ? initials
          : Padding(
              padding: EdgeInsets.all(size * 0.1),
              child: CachedNetworkImage(
                imageUrl: logo,
                errorWidget: (_, _, _) => initials,
              ),
            ),
    );
  }
}

/// The provider's own logo where it has a site or an account with one, else its
/// initials. An address here is loaded from the web; the rest ship with the app.
class _ProviderLogo extends StatelessWidget {
  final String agency;

  const _ProviderLogo(this.agency);

  static const _logos = {
    'SCORE Intelligence': 'https://www.scoreintelligence.in/images/favicon.png',
    'Times Now Navbharat':
        'https://www.timesnownews.com/nimg/tnnassets/images/icons/TN-144.png',
    "People's Pulse":
        'https://peoplespulse.in/wp-content/uploads/2021/01/logo-1.jpg',
    'DeKoder': 'assets/pulse/pollster_dekoder.png',
    'Inside Election': 'assets/pulse/pollster_inside_election.png',
    'Matrize': 'assets/pulse/pollster_matrize.png',
    'News Leader – Matrize': 'assets/pulse/pollster_matrize.png',
    'Poll Mitra': 'assets/pulse/pollster_poll_mitra.png',
    'Spick Media': 'assets/pulse/pollster_spick_media.png',
    'Survey Sarva': 'assets/pulse/pollster_survey_sarva.png',
    'Tehelka Digital': 'assets/pulse/pollster_tehelka_digital.png',
  };

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final words = agency.split(RegExp('[^A-Za-z]+'))
      ..removeWhere((w) => w.isEmpty);
    final initials = Center(
      child: Text(
        words.take(2).map((w) => w[0].toUpperCase()).join(),
        textScaler: TextScaler.noScaling,
        style: _sans(15, color: c.ink, weight: FontWeight.w800),
      ),
    );
    final logo = _logos[agency];
    return Container(
      width: 46,
      height: 46,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // Logos are drawn for a white page, in either theme.
        color: logo == null ? c.surface2 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: logo == null
          ? initials
          : !logo.startsWith('http')
          // A square picture with its own background fills the tile.
          ? Image.asset(logo, fit: BoxFit.cover)
          : Padding(
              padding: const EdgeInsets.all(5),
              child: Image.network(
                logo,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    ColoredBox(color: c.surface2, child: initials),
              ),
            ),
    );
  }
}

Widget _heading(AppColorScheme c, String title, String detail) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 6, 0, 10),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: _sans(18, color: c.ink, weight: FontWeight.w800),
      ),
      Text(detail, style: _sans(12.5, color: c.inkSoft)),
    ],
  ),
);

Widget _card(AppColorScheme c, List<Widget> children) => Container(
  margin: const EdgeInsets.only(bottom: 12),
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: c.surface,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: c.border),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);

Widget _link(
  BuildContext context,
  AppColorScheme c,
  String label,
  String url,
  String source,
) => TextButton(
  onPressed: () => openArticleUrl(context, url: url, source: source, colors: c),
  style: TextButton.styleFrom(
    padding: EdgeInsets.zero,
    alignment: Alignment.centerLeft,
  ),
  child: Text(
    '$label →',
    style: _sans(13, color: c.accent, weight: FontWeight.w700),
  ),
);

Widget _nothing(AppColorScheme c, IconData icon, String title, String detail) =>
    _card(c, [
      Icon(icon, size: 34, color: c.inkFaint),
      const SizedBox(height: 10),
      Text(
        title,
        textAlign: TextAlign.center,
        style: _sans(15, color: c.ink, weight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Text(
        detail,
        textAlign: TextAlign.center,
        style: _sans(13, color: c.inkSoft),
      ),
    ]);

/// The one template of the election's pages: title bar, loading, retry and
/// margins. A change here shows on every page of every state.
class _OutlookPage extends StatefulWidget {
  final String title;
  final String? url;

  /// What sits opposite the title.
  final Widget? Function(BuildContext, AppColorScheme, ElectionOutlook)? action;
  final List<Widget> Function(
    BuildContext,
    AppColorScheme,
    ElectionOutlook,
    Map<String, String> logos,
  )
  sections;

  const _OutlookPage({
    required this.title,
    required this.url,
    required this.sections,
    this.action,
  });

  @override
  State<_OutlookPage> createState() => _OutlookPageState();
}

class _OutlookPageState extends State<_OutlookPage> {
  late Future<ElectionOutlook> _outlook = _load();
  late final Future<Map<String, String>> _logos = _partyLogos(widget.url);

  Future<ElectionOutlook> _load() async => widget.url == null
      ? const ElectionOutlook()
      : await ElectionOutlook.load(widget.url!);

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder(
          future: _outlook,
          builder: (context, snapshot) => FutureBuilder(
            future: _logos,
            builder: (context, logos) {
              final outlook = snapshot.connectionState == ConnectionState.done
                  ? snapshot.data
                  : null;
              return Column(
                children: [
                  _bar(
                    context,
                    c,
                    outlook == null
                        ? null
                        : widget.action?.call(context, c, outlook),
                  ),
                  Expanded(
                    child: outlook != null
                        // All built at once, so a heading can be scrolled to.
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: widget.sections(
                                context,
                                c,
                                outlook,
                                logos.data ?? const <String, String>{},
                              ),
                            ),
                          )
                        : Center(
                            child: snapshot.hasError
                                ? TextButton(
                                    onPressed: () => setState(() {
                                      _outlook = _load();
                                    }),
                                    child: Text(
                                      'Could not load. Try again',
                                      style: _sans(14, color: c.accent),
                                    ),
                                  )
                                : const CircularProgressIndicator(),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, AppColorScheme c, Widget? action) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              color: c.ink,
              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            ),
            Expanded(
              child: Text(
                widget.title,
                style: GoogleFonts.lora(
                  color: c.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ?action,
          ],
        ),
      );
}
