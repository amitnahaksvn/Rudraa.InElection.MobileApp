part of 'election_outlook_pages.dart';

/// A state election's polls on one screen: whose poll, what it says, party by
/// party, how it has moved and what comes next. Laid out on a grid 858 wide
/// and scaled to the phone.
class PollsPage extends StatefulWidget {
  final String title;
  final String? url, photo, expected;

  /// Shown where there is no photo of the state.
  final String fallback;

  /// The election as a story, to follow from the header.
  final NewsArticle? article;

  const PollsPage({
    super.key,
    required this.title,
    this.url,
    this.photo,
    this.fallback = 'assets/pulse/election.jpg',
    this.expected,
    this.article,
  });

  @override
  State<PollsPage> createState() => _PollsPageState();
}

/// The manifestos page's grid.
const _wide = 852.0;

/// This page's width, and the least height everything fits in; a taller screen
/// gives the lists more.
const _pollWide = 858.0;
const _pollTall = 1420.0;

/// The app's theme, under the names the grid uses.
class _Tones {
  final bool dark;
  final Color page,
      card,
      line,
      ink,
      soft,
      accent,
      tint,
      track,
      strong,
      onStrong;

  _Tones(AppColorScheme c, [this.dark = false])
    : page = c.bg,
      card = c.surface,
      line = c.border,
      ink = c.ink,
      soft = c.inkSoft,
      accent = c.accent,
      tint = Color.alphaBlend(c.accentSoft, c.surface),
      track = c.surface2,
      // What is chosen: navy by day, the accent by night.
      strong = dark ? AppColors.accentDark : AppColors.bgDark,
      onStrong = dark ? AppColors.bgDark : Colors.white;
}

/// The navy the headline cards are drawn in, in either theme, deepening to
/// the accent.
final _night = [
  AppColors.bgDark,
  Color.alphaBlend(
    AppColors.accentDark.withValues(alpha: 0.34),
    AppColors.bgDark,
  ),
];

TextStyle _serif(double size, Color color) => GoogleFonts.lora(
  color: color,
  fontSize: size,
  fontWeight: FontWeight.w700,
  height: 1.12,
);

TextStyle _text(double size, Color color, [FontWeight? weight]) => _sans(
  size,
  color: color,
  weight: weight ?? FontWeight.w500,
).copyWith(height: 1.3);

/// The polls page's own palette, from the data of the page shown.
Map<String, int> _pollColors = const {};

/// The colour the design draws a party in: the polls palette, else the one
/// every page uses.
Color _shade(String party) => switch (_pollColors[party]) {
  final int argb => Color(argb),
  _ => _partyColor(party),
};

class _PollsPageState extends State<PollsPage> {
  /// The reader's choice. Until there is one, the newest polls are shown.
  int? _tab;
  int _selected = 0;

  late Future<ElectionOutlook> _outlook = _load();
  late final Future<Map<String, String>> _logos = _partyLogos(widget.url);

  /// The latest past election, for the size of the house.
  ElectionResult? _last;

  /// Turns in the state's past that few remember.
  /// The "Did you know?" card under the polls; switched off for now.
  static const _showFacts = false;

  List<String> _facts = const [];

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  Future<ElectionOutlook> _load() async => widget.url == null
      ? const ElectionOutlook()
      : await ElectionOutlook.load(widget.url!);

  Future<void> _loadLast() async {
    if (widget.url == null) return;
    try {
      final results = await ElectionResult.load(widget.url!);
      if (mounted && results.isNotEmpty) {
        setState(() {
          _last = results.first;
          _facts = _remember(results);
        });
      }
    } catch (_) {
      // The facts are left out; the polls stand without them.
    }
  }

  String get _state {
    // The title arrives in the reader's language, so either ending is cut.
    final ending = tr('{state} Polls').replaceAll('{state}', '').trim();
    return widget.title.replaceFirst(
      RegExp(' (polls|${RegExp.escape(ending)})\$', caseSensitive: false),
      '',
    );
  }

  String get _election {
    final year = RegExp(r'20\d\d').firstMatch(widget.expected ?? '')?.group(0);
    return [tr('Assembly Election'), ?year].join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final t = _Tones(c, Theme.of(context).brightness == Brightness.dark);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: t.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: t.page,
        body: DecoratedBox(
          // A pale wash at the head, as the design has it.
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [t.tint, t.page, t.page],
              stops: const [0, 0.24, 1],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: FutureBuilder(
              future: _outlook,
              builder: (context, snapshot) => FutureBuilder(
                future: _logos,
                builder: (context, logos) => LayoutBuilder(
                  builder: (context, box) {
                    // Clear of the menu's raised middle button.
                    final foot = 14 + MediaQuery.paddingOf(context).bottom;
                    final room = box.maxHeight - foot;
                    final scale = math.min(
                      box.maxWidth / _pollWide,
                      room / _pollTall,
                    );
                    final height = room / scale;
                    _canvas = scale;
                    return Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: _pollWide * scale,
                        height: room,
                        child: FittedBox(
                          child: SizedBox(
                            width: _pollWide,
                            height: height,
                            // Every size is fixed by the grid.
                            child: MediaQuery.withNoTextScaling(
                              child: Material(
                                type: MaterialType.transparency,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 29,
                                  ),
                                  child: _page(
                                    context,
                                    c,
                                    t,
                                    snapshot.connectionState ==
                                            ConnectionState.done
                                        ? snapshot.data
                                        : null,
                                    snapshot.hasError,
                                    logos.data ?? const {},
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(
    BuildContext context,
    AppColorScheme c,
    _Tones t,
    ElectionOutlook? outlook,
    bool failed,
    Map<String, String> logos,
  ) {
    _alliances = outlook?.alliances ?? const {};
    _partyColors = outlook?.partyColors ?? const {};
    _pollColors = outlook?.pollColors ?? const {};
    // Marks the data carries, kept apart so they win over the results'.
    if (outlook != null && outlook.partyLogos.isNotEmpty) {
      logos = {
        ...logos,
        for (final e in outlook.partyLogos.entries) 'data:${e.key}': e.value,
      };
    }
    final tab = _tab ?? ((outlook?.after.isEmpty ?? true) ? 0 : 1);
    final polls = outlook == null
        ? <Poll>[]
        : [...tab == 0 ? outlook.before : outlook.after];
    // Surveys before estimates, each newest first.
    polls.sort((a, b) {
      if ((a.kind == null) != (b.kind == null)) return a.kind == null ? -1 : 1;
      return (pollDate(b.publishedOn) ?? DateTime(0)).compareTo(
        pollDate(a.publishedOn) ?? DateTime(0),
      );
    });
    final index = polls.isEmpty ? 0 : _selected.clamp(0, polls.length - 1);
    final poll = polls.isEmpty ? null : polls[index];
    if (poll != null && poll.leaders.isNotEmpty) _leaderPhotos(poll);
    final seats = poll == null ? const <PollSeats>[] : rankedFigures(poll);
    // Exit polls fall on the same days, so there is no trend to draw: the
    // card beside the takeaways averages the providers instead.
    final trend = tab == 1 ? _consensus(t, polls, logos) : _trend(t, polls);
    const gap = SizedBox(height: 12);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 80, child: _title(t, tab)),
        gap,
        if (outlook == null)
          Expanded(
            child: Center(
              child: failed
                  ? TextButton(
                      onPressed: () => setState(() => _outlook = _load()),
                      child: Text(
                        tr('Could not load. Try again'),
                        style: _text(30, t.accent),
                      ),
                    )
                  : const CircularProgressIndicator(),
            ),
          )
        else if (tab == 1 && (poll == null || seats.isEmpty)) ...[
          // Nothing to compare yet: the exit-polls card sits in the middle.
          const Spacer(),
          SizedBox(height: 314, child: _awaited(t)),
          const Spacer(flex: 2),
        ] else if (poll == null || seats.isEmpty) ...[
          SizedBox(height: 270, child: _none(t, tab)),
          gap,
          Expanded(
            child: switch (_last) {
              final last? => _lastTime(t, last, logos),
              null => const SizedBox(),
            },
          ),
        ] else ...[
          // A little air under the title before the providers.
          const SizedBox(height: 30),
          SizedBox(height: 150, child: _providers(t, polls, index)),
          const Spacer(),
          SizedBox(
            height: 314,
            child: _snapshot(c, t, outlook, poll, seats, tab, logos),
          ),
          const Spacer(),
          // Rows sized to their parties, so the page keeps some air.
          SizedBox(
            height: 100 + 68.0 * math.min(5, _table(poll).length),
            child: _parties(c, t, outlook, poll, logos),
          ),
          const Spacer(),
          SizedBox(
            height: 356,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _takeaways(t, poll, seats, logos)),
                if (trend != null) ...[
                  const SizedBox(width: 14),
                  Expanded(child: trend),
                ],
              ],
            ),
          ),
        ],
        if (_showFacts && _facts.isNotEmpty) ...[
          gap,
          SizedBox(height: 108, child: _didYouKnow(t)),
        ],
      ],
    );
  }

  /// How much the page's grid is shrunk on this screen.
  double _canvas = 1;

  Widget _title(_Tones t, int tab) => Row(
    children: [
      AppBackButton(scale: _canvas),
      const SizedBox(width: 6),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trf('{state} Polls', {'state': _state}),
                style: _text(40, t.ink, FontWeight.w800).copyWith(height: 1.15),
              ),
              Text(_election, style: _text(23, t.soft)),
            ],
          ),
        ),
      ),
      const SizedBox(width: 14),
      SizedBox(
        width: 316,
        height: 62,
        child: _PollToggle(
          tones: t,
          selected: tab,
          onChanged: (i) => setState(() {
            _tab = i;
            _selected = 0;
          }),
        ),
      ),
    ],
  );

  Widget _box(
    _Tones t,
    List<Widget> children, {
    EdgeInsets padding = const EdgeInsets.fromLTRB(22, 16, 22, 14),
  }) => Container(
    padding: padding,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: t.card,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: t.line, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14105AA8),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  /// Whose poll the page shows; a tap changes every block below.
  Widget _providers(_Tones t, List<Poll> polls, int index) {
    // Four or fewer share the row; more are swiped through.
    final width = polls.length > 4
        ? 174.0
        : (800 - 12 * (polls.length - 1)) / polls.length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 12,
        children: [
          for (final (i, p) in polls.indexed)
            Semantics(
              button: true,
              selected: i == index,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _selected = i),
                child: Container(
                  width: width,
                  height: 150,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: i == index ? null : t.card,
                    gradient: i == index
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              t.strong,
                              Color.lerp(t.strong, t.accent, 0.5)!,
                            ],
                          )
                        : null,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x14105AA8),
                        blurRadius: 12,
                        offset: Offset(0, 5),
                      ),
                    ],
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: i == index ? t.accent : t.line,
                      width: i == index ? 2 : 1.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: _ProviderLogo(p.agency, size: 62, url: p.logo),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 46,
                        child: Center(
                          child: Text(
                            p.agency,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: _text(
                              18,
                              i == index ? t.onStrong : t.ink,
                              FontWeight.w700,
                            ).copyWith(height: 1.12),
                          ),
                        ),
                      ),
                      Text(
                        (p.kind ?? p.publishedOn ?? '').replaceFirst(
                          RegExp(r' \d{4}$'),
                          '',
                        ),
                        style: _text(
                          17,
                          i == index ? t.onStrong : t.soft,
                        ).copyWith(height: 1.2),
                      ),
                      const SizedBox(height: 3),
                      // The mark under the chosen one.
                      Container(
                        width: 62,
                        height: 5,
                        decoration: ShapeDecoration(
                          color: i != index
                              ? Colors.transparent
                              : t.dark
                              ? AppColors.bgDark
                              : AppColors.accentDark,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The state's past, one surprise at a time.
  Widget _didYouKnow(_Tones t) => _box(
    t,
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
    [
      Expanded(
        child: Row(
          children: [
            Icon(Icons.lightbulb_rounded, size: 48, color: t.accent),
            const SizedBox(width: 18),
            Expanded(child: _Turns([for (final f in _facts) _fact(t, f)], t)),
          ],
        ),
      ),
    ],
  );

  Widget _fact(_Tones t, String fact) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: 690,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('Did you know?'),
            style: _text(22, t.accent, FontWeight.w800),
          ),
          Text(fact, style: _text(19, t.ink).copyWith(height: 1.2)),
        ],
      ),
    ),
  );

  /// The headline of the chosen poll over its two leaders.
  Widget _snapshot(
    AppColorScheme c,
    _Tones t,
    ElectionOutlook outlook,
    Poll poll,
    List<PollSeats> seats,
    int tab,
    Map<String, String> logos,
  ) {
    final lead = seats.first;
    final next = seats.length > 1 ? seats[1] : null;
    final close = tooClose(seats, poll);
    final unit = poll.voteOnly ? '%' : '';
    final story = next == null
        ? trf('{party} is projected at {amount}.', {
            'party': lead.party,
            'amount': '${pollRange(lead)}$unit',
          })
        : close
        ? trf('{party} and {other} are neck-and-neck.', {
            'party': lead.party,
            'other': next.party,
          })
        : poll.voteOnly
        ? trf('{party} leads {other} on share of the vote.', {
            'party': lead.party,
            'other': next.party,
          })
        : trf('{party} is ahead of {other}.', {
            'party': lead.party,
            'other': next.party,
          });
    final by = next == null
        ? 0
        : (_mid(lead) - _mid(next)).toStringAsFixed(poll.voteOnly ? 1 : 0);
    final verdict = next == null
        ? null
        : !close
        ? poll.voteOnly
              ? trf('{party} ahead by {n} points', {
                  'party': lead.party,
                  'n': '$by',
                })
              : trf('{party} ahead by {n} seats', {
                  'party': lead.party,
                  'n': '$by',
                })
        : poll.voteOnly
        ? tr('The gap is within the margin of error')
        : tr('The two ranges overlap');
    final heading = [
      poll.kind?.toUpperCase() ??
          (tab == 0 ? tr('POLL SNAPSHOT') : tr('EXIT POLL SNAPSHOT')),
      if (poll.sample case final n?) trf('{n} asked', {'n': '$n'}),
      if (poll.marginOfError case final e?) '±$e%',
    ].join('  ·  ');

    Widget leader(PollSeats s) {
      Color mixed(double a) => Color.alphaBlend(
        _shade(s.party).withValues(alpha: a),
        AppColors.bgDark,
      );
      return Expanded(
        child: Container(
          height: 124,
          padding: const EdgeInsets.fromLTRB(22, 0, 18, 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [mixed(0.95), mixed(0.7)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _shade(s.party), width: 1.5),
          ),
          child: Row(
            children: [
              ClipOval(
                child: ColoredBox(
                  color: Colors.white,
                  child: _mark(s.party, logos, 104),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pollRange(s)}$unit',
                        style: _text(
                          50,
                          Colors.white,
                          FontWeight.w800,
                        ).copyWith(height: 1.05),
                      ),
                      Text(
                        s.party,
                        style: _text(23, Colors.white, FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(40, 16, 40, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _night,
        ),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  heading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _text(19, const Color(0xFFBFE0FF), FontWeight.w700),
                ),
              ),
              // Where the figures come from, a tap from the card.
              if (poll.url case final link?) ...[
                Semantics(
                  button: true,
                  label: trf('Source: {agency}', {'agency': poll.agency}),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => openArticleUrl(
                      context,
                      url: link,
                      source: poll.agency,
                      colors: c,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tr('Source'),
                            style: _text(
                              19,
                              const Color(0xFF7FD1FF),
                              FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.open_in_new_rounded,
                            size: 22,
                            color: Color(0xFF7FD1FF),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                tooltip: tr('View details'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 40,
                  height: 34,
                ),
                onPressed: () => _details(c, outlook, poll, logos),
                icon: const Icon(
                  Icons.info_outline_rounded,
                  size: 32,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          // Indic scripts stand taller than Latin: each line keeps its place.
          SizedBox(
            height: 49,
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                close
                    ? tr('Too Close to Call')
                    : trf('{party} Ahead', {'party': lead.party}),
                style: _text(
                  42,
                  Colors.white,
                  FontWeight.w800,
                ).copyWith(height: 1.15),
              ),
            ),
          ),
          SizedBox(
            height: 29,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                story,
                maxLines: 1,
                style: _text(21, const Color(0xFFD7E6F5)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 146,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: Row(
                    spacing: 14,
                    children: [leader(lead), if (next != null) leader(next)],
                  ),
                ),
                if (verdict != null)
                  // A longer verdict shrinks to the card's width.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 30),
                      decoration: const ShapeDecoration(
                        color: Color(0xFFFFE08A),
                        shape: StadiumBorder(),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.balance_rounded,
                            size: 28,
                            color: AppColors.bgDark,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            verdict,
                            style: _text(22, AppColors.bgDark, FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The parties an alliance is marked by, from the data of the page shown.
  Map<String, List<String>> _alliances = const {};

  /// A party's mark: the data's own, else the results' logo, else initials. An
  /// alliance the data names is drawn as its members' marks, overlapped.
  Widget _mark(String party, Map<String, String> logos, double size) {
    final members = _alliances[party];
    if (members != null &&
        members.length >= 2 &&
        logos['data:$party'] == null) {
      return SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: _mark(members[0], logos, size * 0.7),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: _mark(members[1], logos, size * 0.7),
            ),
          ],
        ),
      );
    }
    final url = logos['data:$party'];
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.05),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD6E6F8), width: 2),
      ),
      child: _PartyMark(
        party,
        url == null ? logos : {party: url},
        size,
        alliances: _alliances,
      ),
    );
  }

  /// Every party's estimate against the majority mark.
  Widget _parties(
    AppColorScheme c,
    _Tones t,
    ElectionOutlook outlook,
    Poll poll,
    Map<String, String> logos,
  ) {
    final rows = _table(poll).take(5).toList();
    final inSeats = rows.any((r) => r.seats != null);
    final house = poll.house ?? _last?.totalSeats;
    final majority = house == null ? null : house ~/ 2 + 1;
    final full = house ?? rows.fold<num>(1, (a, r) => math.max(a, r.top));
    return _box(t, [
      SizedBox(
        height: 36,
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  inSeats
                      ? tr('Party-wise Seat Estimates')
                      : tr('Party-wise Vote Share'),
                  style: _text(26, t.ink, FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (house != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: t.track,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  trf('{n} Seats  •  {majority} for Majority', {
                    'n': '$house',
                    'majority': '$majority',
                  }),
                  style: _text(17, t.ink),
                ),
              ),
          ],
        ),
      ),
      if (inSeats && majority != null)
        // Over the dashed line that runs down the bars.
        SizedBox(
          height: 30,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(
                left: _barLeft + _barWidth * majority / full - 66,
              ),
              child: Container(
                width: 132,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: t.strong,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  trf('{n} (Majority)', {'n': '$majority'}),
                  style: _text(16, t.onStrong, FontWeight.w700),
                ),
              ),
            ),
          ),
        )
      else
        const SizedBox(height: 8),
      Expanded(
        child: Stack(
          children: [
            Column(
              children: [
                for (final r in rows)
                  Expanded(
                    child: _partyRow(
                      t,
                      logos,
                      party: r.party,
                      value: r.seats ?? r.vote ?? '',
                      low: r.seats != null ? r.low / full : r.share ?? 0,
                      high: r.seats != null ? r.top / full : r.share ?? 0,
                    ),
                  ),
              ],
            ),
            if (inSeats && majority != null)
              Positioned(
                left: _barLeft + _barWidth * majority / full - 1,
                top: 0,
                bottom: 0,
                width: 2,
                child: CustomPaint(painter: _Dashes(t.soft)),
              ),
          ],
        ),
      ),
    ]);
  }

  static const _barLeft = 200.0, _barWidth = 440.0;

  /// A bar solid to the low figure and pale on to the high one.
  Widget _partyRow(
    _Tones t,
    Map<String, String> logos, {
    required String party,
    required String value,
    required double low,
    required double high,
    String? beside,
  }) {
    Widget fill(double to, Color color) => Positioned(
      left: 0,
      top: 0,
      bottom: 0,
      width: _barWidth * to.clamp(0, 1),
      child: DecoratedBox(
        decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      ),
    );
    return Row(
      children: [
        _mark(party, logos, 58),
        const SizedBox(width: 14),
        SizedBox(
          width: _barLeft - 72,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  party == 'Others' ? tr('Others') : party,
                  style: _text(
                    23,
                    t.ink,
                    FontWeight.w700,
                  ).copyWith(height: 1.1),
                ),
                if (beside != null)
                  Text(
                    trf('{n} vote', {'n': beside}),
                    style: _text(15, t.soft).copyWith(height: 1.1),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: _barWidth,
          height: 13,
          child: Stack(
            children: [
              fill(1, t.track),
              fill(high, _shade(party).withValues(alpha: 0.4)),
              fill(low, _shade(party)),
            ],
          ),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text('  $value', style: _text(27, t.ink, FontWeight.w800)),
          ),
        ),
      ],
    );
  }

  Widget _none(_Tones t, int tab) => _box(t, [
    const Spacer(),
    Icon(
      tab == 0 ? Icons.poll_outlined : Icons.how_to_vote_outlined,
      size: 64,
      color: t.accent,
    ),
    const SizedBox(height: 18),
    Text(
      tab == 0 ? tr('No opinion polls yet') : tr('No exit polls yet'),
      textAlign: TextAlign.center,
      style: _text(34, t.ink, FontWeight.w800),
    ),
    const SizedBox(height: 10),
    Text(
      tab == 0
          ? tr('Published surveys will appear here with the agency and date.')
          : tr(
              'The law allows them to be published only after the last phase of voting has closed.',
            ),
      textAlign: TextAlign.center,
      style: _text(22, t.soft),
    ),
    const Spacer(),
  ]);

  /// Who won what at the last election, shown until there is a poll.
  Widget _lastTime(_Tones t, ElectionResult last, Map<String, String> logos) {
    final line = _barLeft + _barWidth * last.majority / last.totalSeats;
    return _box(t, [
      Row(
        children: [
          Expanded(
            child: Text(
              trf('How it voted in {year}', {'year': '${last.year}'}),
              style: _text(26, t.ink, FontWeight.w800),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: t.track,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              trf('{n} Seats  •  {majority} for Majority', {
                'n': '${last.totalSeats}',
                'majority': '${last.majority}',
              }),
              style: _text(17, t.ink),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Expanded(
        child: Stack(
          children: [
            Column(
              children: [
                for (final p in last.parties.take(5))
                  Expanded(
                    child: _partyRow(
                      t,
                      logos,
                      party: p.abbreviation,
                      value: '${p.seats}',
                      low: p.seats / last.totalSeats,
                      high: p.seats / last.totalSeats,
                    ),
                  ),
              ],
            ),
            Positioned(
              left: line - 1,
              top: 0,
              bottom: 0,
              width: 2,
              child: CustomPaint(painter: _Dashes(t.soft)),
            ),
          ],
        ),
      ),
    ]);
  }

  /// Why there is nothing yet, and what has to happen first.
  Widget _awaited(_Tones t) {
    const pale = Color(0xFFD7E6F5);
    Widget step(IconData icon, String name, String when, bool here) => Expanded(
      child: Column(
        children: [
          CircleAvatar(
            radius: 31,
            backgroundColor: here
                ? const Color(0xFFFFE08A)
                : const Color(0x29FFFFFF),
            child: Icon(
              icon,
              size: 34,
              color: here ? AppColors.bgDark : Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(name, style: _text(20, Colors.white, FontWeight.w800)),
          Text(when, style: _text(17, pale)),
        ],
      ),
    );
    const joint = Padding(
      padding: EdgeInsets.only(top: 30),
      child: SizedBox(
        width: 50,
        height: 3,
        child: ColoredBox(color: Color(0x66FFFFFF)),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(34, 20, 34, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _night,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('EXIT POLLS'),
            style: _text(19, const Color(0xFFBFE0FF), FontWeight.w700),
          ),
          Text(
            tr('No exit polls yet'),
            style: _text(42, Colors.white, FontWeight.w800),
          ),
          Text(
            tr(
              'The law allows them to be published only after the last phase of voting has closed.',
            ),
            style: _text(20, pale).copyWith(height: 1.25),
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              step(
                Icons.how_to_vote_rounded,
                tr('Voting'),
                widget.expected ?? tr('To be announced'),
                true,
              ),
              joint,
              step(
                Icons.poll_rounded,
                tr('Exit polls'),
                tr('When voting ends'),
                false,
              ),
              joint,
              step(
                Icons.emoji_events_rounded,
                tr('Results'),
                tr('After counting'),
                false,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Each provider's leader photos, looked up once and kept: opening the
  /// details again, or another provider and back, asks for nothing more.
  final _photoLookups = <String, Future<Map<String, String>>>{};

  /// The photos of [poll]'s leaders, started as soon as the poll is on screen
  /// and fetched into the image cache, so they are there when the details
  /// open.
  Future<Map<String, String>> _leaderPhotos(Poll poll) =>
      _photoLookups.putIfAbsent(poll.agency, () async {
        final found = await _findLeaderPhotos(poll);
        if (mounted) {
          for (final url in [
            for (final l in poll.leaders) ?(l.photo ?? found[l.name]),
          ]) {
            precacheImage(
              CachedNetworkImageProvider(url),
              context,
              onError: (_, _) {},
            );
          }
        }
        return found;
      });

  /// Each named leader's photo, from the app's own people records.
  Future<Map<String, String>> _findLeaderPhotos(Poll poll) async {
    final repo = CandidateRepository(const ApiClient());
    final found = <String, String>{};
    await Future.wait([
      for (final l in poll.leaders)
        () async {
          try {
            final people = await repo.getCandidatePeople(
              search: l.name,
              limit: 5,
            );
            // Names are spelt differently in polls and records ("Sukhbir
            // Badal" / "Sukhbir Singh Badal"), so match on the words, and
            // prefer the same party, then the better-known person.
            List<String> words(String n) =>
                n.toLowerCase().split(RegExp('[^a-z]+'))
                  ..removeWhere((w) => w.isEmpty);
            // "Azad" and "Aazad" are one name: ignore doubled letters.
            String joined(String n) => words(
              n,
            ).join().replaceAllMapped(RegExp('(.)\\1+'), (m) => m[1]!);
            final want = words(l.name);
            int rank(CandidatePerson p) {
              final got = words(p.personName);
              final same = joined(p.personName) == joined(l.name);
              final within = want.every(got.contains);
              if (!same && !within) return -1;
              final party = p.partyCode?.toLowerCase();
              final mine = l.party.toLowerCase();
              final samePartyBonus =
                  party == mine || (party == 'inc' && mine == 'congress')
                  ? 1
                  : 0;
              return (same ? 4 : 2) + samePartyBonus;
            }

            final hits =
                [
                  for (final p in people)
                    if (p.photoImageUrl != null && rank(p) >= 0) p,
                ]..sort((a, b) {
                  final byRank = rank(b).compareTo(rank(a));
                  return byRank != 0
                      ? byRank
                      : (b.popularityScore ?? 0).compareTo(
                          a.popularityScore ?? 0,
                        );
                });
            if (hits.firstOrNull?.photoImageUrl case final url?) {
              found[l.name] = url;
            }
          } catch (_) {
            // No photo: the initial stands in.
          }
        }(),
    ]);
    return found;
  }

  /// All that the chosen provider published.
  Future<void> _details(
    AppColorScheme c,
    ElectionOutlook outlook,
    Poll poll,
    Map<String, String> logos,
  ) {
    Widget card(String title, IconData icon, List<Widget> children) =>
        Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: c.ink.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.ink.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: _sans(14.5, color: c.ink, weight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        );
    // A party, its figure and a bar sized against the largest in the list.
    Widget bar(String party, String value, double fraction) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: _shade(party),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  party,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(13.5, color: c.ink, weight: FontWeight.w600),
                ),
              ),
              Text(
                value,
                style: _sans(13.5, color: c.ink, weight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction.clamp(0.02, 1.0),
              minHeight: 6,
              color: _shade(party),
              backgroundColor: c.ink.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
    Widget chip(IconData icon, String text, String tip) => Tooltip(
      message: tip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: c.accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: c.accent),
            const SizedBox(width: 4),
            Text(
              text,
              style: _sans(11.5, color: c.ink, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
    Widget initials(String name) => Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      color: c.accent.withValues(alpha: 0.14),
      child: Text(
        name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
        style: _sans(22, color: c.accent, weight: FontWeight.w800),
      ),
    );
    // A chief-minister choice: photo with the party's mark on its corner.
    Widget chief(PollLeader l, double top, bool first, String? photo) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 66,
                height: 62,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      child: Container(
                        width: 56,
                        height: 56,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: first
                                ? _shade(l.party)
                                : c.ink.withValues(alpha: 0.1),
                            width: first ? 2.5 : 1.5,
                          ),
                        ),
                        child: photo == null
                            ? initials(l.name)
                            : CachedNetworkImage(
                                imageUrl: photo,
                                fit: BoxFit.cover,
                                // A thumbnail's worth of pixels, not the
                                // whole portrait.
                                memCacheWidth: 168,
                                fadeInDuration: const Duration(
                                  milliseconds: 150,
                                ),
                                placeholder: (_, _) => initials(l.name),
                                errorWidget: (_, _, _) => initials(l.name),
                              ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: _mark(l.party, logos, 34),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(
                              first ? 15.5 : 14,
                              color: c.ink,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${l.pct}%',
                          style: _sans(
                            first ? 17 : 14.5,
                            color: c.ink,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    Text(l.party, style: _sans(12, color: c.inkSoft)),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (l.pct / top).toDouble().clamp(0.02, 1.0),
                        minHeight: 6,
                        color: _shade(l.party),
                        backgroundColor: c.ink.withValues(alpha: 0.08),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
    final photos = _leaderPhotos(poll);
    final table = _table(poll);
    final useSeats = table.any((r) => r.seats != null);
    final maxSeats = table.fold<num>(1, (m, r) => r.top > m ? r.top : m);
    final maxShare = table.fold<double>(
      0.01,
      (m, r) => (r.share ?? 0) > m ? r.share! : m,
    );
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      // Up from the bottom to part of the screen, like the app's other
      // popups; drag it higher to read on.
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            Row(
              children: [
                _ProviderLogo(poll.agency, size: 46, url: poll.logo),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        poll.agency,
                        style: _sans(18, color: c.ink, weight: FontWeight.w800),
                      ),
                      if (poll.publishedOn case final d?)
                        Text(
                          trf('Published {date}', {'date': d}),
                          style: _sans(12.5, color: c.inkSoft),
                        ),
                      if (poll.sample != null || poll.marginOfError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (poll.sample case final n?)
                                chip(
                                  Icons.groups_rounded,
                                  '$n',
                                  tr('People asked'),
                                ),
                              if (poll.marginOfError case final e?)
                                chip(
                                  Icons.straighten_rounded,
                                  '±$e%',
                                  tr('Margin of error'),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('Close'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: c.inkSoft),
                ),
              ],
            ),
            if (poll.leaders.isNotEmpty)
              FutureBuilder<Map<String, String>>(
                future: photos,
                builder: (context, found) =>
                    card(tr('Preferred chief minister'), Icons.person_rounded, [
                      for (final (i, l) in poll.leaders.indexed)
                        chief(
                          l,
                          poll.leaders.first.pct.toDouble(),
                          i == 0,
                          l.photo ?? found.data?[l.name],
                        ),
                    ]),
              ),
            if (poll.partySeats.isNotEmpty)
              card(tr('Alliance seats'), Icons.handshake_rounded, [
                for (final s in poll.seats)
                  bar(
                    s.party,
                    [
                      for (final v in poll.shares)
                        if (v.party == s.party) '${pollRange(v)}%',
                      pollRange(s),
                    ].join('  ·  '),
                    s.high /
                        poll.seats.fold<num>(
                          1,
                          (m, x) => x.high > m ? x.high : m,
                        ),
                  ),
              ]),
            card(
              useSeats ? tr('Projected seats') : tr('Vote share'),
              Icons.how_to_vote_rounded,
              [
                for (final r in table)
                  bar(
                    r.party,
                    [?r.vote, ?r.seats].join('  ·  '),
                    useSeats ? r.top / maxSeats : (r.share ?? 0) / maxShare,
                  ),
              ],
            ),
            card(tr('About this poll'), Icons.info_outline_rounded, [
              if (poll.method case final m?)
                Text(m, style: _sans(13, color: c.ink).copyWith(height: 1.4)),
              if (poll.sample == null && poll.marginOfError == null)
                Text(
                  tr(
                    'The provider did not publish a sample size or margin of error.',
                  ),
                  style: _sans(12.5, color: c.inkSoft),
                ),
              if (poll.note case final note?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    note,
                    style: _sans(12.5, color: c.inkSoft).copyWith(height: 1.4),
                  ),
                ),
              if (poll.url case final link?)
                _link(context, c, tr('See the source'), link, poll.agency),
            ]),
            if (outlook.issues case final issues?)
              card(tr('Key issues'), Icons.flag_rounded, [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in issues.items)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          item,
                          style: _sans(
                            12.5,
                            color: c.ink,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                if (issues.url case final link?)
                  _link(
                    context,
                    c,
                    tr('Read the analysis'),
                    link,
                    issues.source,
                  ),
              ]),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: c.inkSoft),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tr('Polls are estimates, not results, and can be wrong.'),
                    style: _sans(12, color: c.inkSoft),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The leading parties' seats month by month, averaged where a month has
  /// more than one poll. Null until two months have polls.
  Widget? _trend(_Tones t, List<Poll> polls) {
    final dated = [
      for (final p in polls)
        if (!p.voteOnly && p.kind == null)
          if (pollDate(p.publishedOn) case final date?) (date, p),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final all = {
      for (final (d, _) in dated) DateTime(d.year, d.month),
    }.toList();
    if (all.length < 2) return null;
    final months = all;
    final lines = [
      for (final party in rankedFigures(
        dated.last.$2,
      ).where((s) => s.party != 'Others').take(3).map((s) => s.party))
        (
          party: party,
          points: [
            for (final (i, month) in months.indexed)
              if ([
                    for (final (d, p) in dated)
                      if (d.year == month.year && d.month == month.month)
                        for (final s in p.seats)
                          if (_same(s.party) == _same(party)) _mid(s),
                  ]
                  case final values when values.isNotEmpty)
                (i, values.reduce((a, b) => a + b) / values.length),
          ],
        ),
    ];
    return _box(t, padding: const EdgeInsets.fromLTRB(18, 14, 14, 10), [
      Row(
        children: [
          Expanded(
            child: Text(
              tr('Poll Trend'),
              style: _text(23, t.ink, FontWeight.w800),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Expanded(
        child: CustomPaint(
          painter: _Lines(
            [for (final l in lines) (_shade(l.party), l.points)],
            [for (final m in months) _months[m.month - 1]],
            t.line,
            _text(17, t.soft),
          ),
        ),
      ),
      const SizedBox(height: 10),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 16,
          children: [
            for (final l in lines)
              Row(
                children: [
                  CircleAvatar(radius: 7, backgroundColor: _shade(l.party)),
                  const SizedBox(width: 6),
                  Text(l.party, style: _text(16, t.ink)),
                ],
              ),
          ],
        ),
      ),
    ]);
  }

  /// What the exit polls say together: each party's average and the widest
  /// range any provider gave, and in how many of them the leader has a
  /// majority. Null until two providers have published seats.
  Widget? _consensus(_Tones t, List<Poll> polls, Map<String, String> logos) {
    final usable = [
      for (final p in polls)
        if (p.kind == null && !p.voteOnly && rankedFigures(p).isNotEmpty) p,
    ];
    if (usable.length < 2) return null;
    final byParty = <String, List<PollSeats>>{};
    for (final p in usable) {
      for (final s in rankedFigures(p)) {
        (byParty[_same(s.party)] ??= []).add(s);
      }
    }
    final rows = [
      for (final e in byParty.entries)
        if (e.key != 'Others')
          (
            party: e.key,
            avg: e.value.map(_mid).reduce((a, b) => a + b) / e.value.length,
            low: e.value.map((s) => s.low).reduce((a, b) => math.min(a, b)),
            high: e.value.map((s) => s.high).reduce((a, b) => math.max(a, b)),
          ),
    ]..sort((a, b) => b.avg.compareTo(a.avg));
    if (rows.isEmpty) return null;
    final house = usable.first.house ?? _last?.totalSeats;
    final majority = house == null ? null : house ~/ 2 + 1;
    final top = rows.first;
    final crossing = majority == null
        ? null
        : usable.where((p) {
            final s = rankedFigures(
              p,
            ).where((x) => _same(x.party) == top.party);
            return s.isNotEmpty && _mid(s.first) >= majority;
          }).length;
    return _box(t, padding: const EdgeInsets.fromLTRB(18, 14, 14, 10), [
      Row(
        children: [
          Expanded(
            child: Text(
              tr('Exit Poll Average'),
              style: _text(23, t.ink, FontWeight.w800),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: t.track,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              trf('{n} polls', {'n': '${usable.length}'}),
              style: _text(16, t.ink),
            ),
          ),
        ],
      ),
      for (final r in rows.take(4))
        Expanded(
          child: Row(
            children: [
              _mark(r.party, logos, 46),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  r.party,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _text(19, t.ink, FontWeight.w700),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${r.avg.round()}',
                    style: _text(24, t.ink, FontWeight.w800),
                  ),
                  Text('${r.low}–${r.high}', style: _text(14, t.soft)),
                ],
              ),
            ],
          ),
        ),
      if (crossing != null && majority != null)
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 4),
          child: Text(
            trf('{party} crosses {majority} in {n} of {total}.', {
              'party': top.party,
              'majority': '$majority',
              'n': '$crossing',
              'total': '${usable.length}',
            }),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text(16, t.accent, FontWeight.w700),
          ),
        ),
    ]);
  }

  Widget _takeaways(
    _Tones t,
    Poll poll,
    List<PollSeats> seats,
    Map<String, String> logos,
  ) {
    String amount(PollSeats s) => poll.voteOnly
        ? trf('{n}% of the vote', {'n': pollRange(s)})
        : trf('{n} seats', {'n': pollRange(s)});
    final close = tooClose(seats, poll);
    final third = seats.where((s) => s.party != 'Others').skip(2).firstOrNull;
    String majorityLine(ElectionResult last) => trf(
      '{n} of {total} seats are needed for a majority.',
      {'n': '${last.majority}', 'total': '${last.totalSeats}'},
    );
    final points = [
      (
        Icons.track_changes_rounded,
        t.accent,
        trf(
          close
              ? '{party} is leading with {amount}, but the race remains tight.'
              : '{party} is leading with {amount}.',
          {'party': seats[0].party, 'amount': amount(seats[0])},
        ),
      ),
      if (seats.length > 1)
        (
          Icons.trending_up_rounded,
          const Color(0xFF12A07A),
          trf(
            close
                ? '{party} is close behind at {amount} and can’t be ruled out.'
                : '{party} is second with {amount}.',
            {'party': seats[1].party, 'amount': amount(seats[1])},
          ),
        ),
      if (poll.leaders.firstOrNull case final top?)
        (
          Icons.groups_rounded,
          const Color(0xFF7A4BE0),
          trf('{name} is the top choice for chief minister: {n}%.', {
            'name': top.name,
            'n': '${top.pct}',
          }),
        )
      else if (third != null)
        (
          Icons.groups_rounded,
          const Color(0xFF7A4BE0),
          trf('{party} is third with {amount}.', {
            'party': third.party,
            'amount': amount(third),
          }),
        )
      else if (_last case final last?)
        (Icons.flag_rounded, const Color(0xFFE08A1E), majorityLine(last)),
    ];
    // Always four points: majority mark, then the lead, then the poll itself.
    final hasFlag = points.any((p) => p.$1 == Icons.flag_rounded);
    if (!hasFlag && _last != null) {
      points.add((
        Icons.flag_rounded,
        const Color(0xFFE08A1E),
        majorityLine(_last!),
      ));
    }
    if (points.length < 4 && seats.length > 1) {
      final gap = (_mid(seats[0]) - _mid(seats[1])).abs().round();
      final by = poll.voteOnly
          ? trf('{n}% of the vote', {'n': '$gap'})
          : trf('{n} seats', {'n': '$gap'});
      points.add((
        Icons.compare_arrows_rounded,
        const Color(0xFFD64A6B),
        close
            ? trf(
                'The gap between {party} and {other} is only {amount}, well within the poll’s error.',
                {
                  'party': seats[0].party,
                  'other': seats[1].party,
                  'amount': by,
                },
              )
            : trf('{party} leads {other} by {amount}.', {
                'party': seats[0].party,
                'other': seats[1].party,
                'amount': by,
              }),
      ));
    }
    if (points.length < 4) {
      final error = poll.marginOfError;
      final published = poll.publishedOn;
      points.add((
        Icons.groups_2_rounded,
        const Color(0xFF0E7C86),
        poll.sample != null
            ? trf(
                error != null
                    ? 'Based on a {agency} survey of {n} people, ±{error}%.'
                    : 'Based on a {agency} survey of {n} people.',
                {
                  'agency': poll.agency,
                  'n': '${poll.sample}',
                  'error': '$error',
                },
              )
            : trf(
                published != null
                    ? 'This is {agency}’s estimate, published {date}.'
                    : 'This is {agency}’s estimate.',
                {'agency': poll.agency, 'date': '$published'},
              ),
      ));
    }
    return _box(t, padding: const EdgeInsets.fromLTRB(18, 14, 14, 10), [
      Row(
        children: [
          Expanded(
            child: Text(
              tr('Key Takeaways'),
              style: _text(24, t.ink, FontWeight.w800),
            ),
          ),
          Icon(
            Icons.format_quote_rounded,
            size: 38,
            color: t.soft.withValues(alpha: 0.3),
          ),
        ],
      ),
      for (final (icon, color, text) in points)
        Expanded(
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 32, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _text(
                    19,
                    t.ink,
                    FontWeight.w600,
                  ).copyWith(height: 1.2),
                ),
              ),
            ],
          ),
        ),
    ]);
  }
}

/// One page at a time: the next after five seconds, or on a swipe.
class _Turns extends StatefulWidget {
  final List<Widget> pages;
  final _Tones tones;

  const _Turns(this.pages, this.tones);

  @override
  State<_Turns> createState() => _TurnsState();
}

class _TurnsState extends State<_Turns> {
  final _pages = PageController();
  Timer? _timer;
  int _at = 0;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  /// Starts the five seconds afresh, so a swiped-to page gets all of them.
  void _wait() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      if (widget.pages.length > 1 && _pages.hasClients) {
        _pages.nextPage(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
      _wait();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tones;
    final count = widget.pages.length;
    return Stack(
      children: [
        PageView.builder(
          controller: _pages,
          // Without an end, so it goes round.
          itemCount: count > 1 ? null : 1,
          onPageChanged: (i) {
            setState(() => _at = i % count);
            _wait();
          },
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: widget.pages[i % count],
          ),
        ),
        if (count > 1)
          Positioned(
            left: 0,
            bottom: 8,
            child: Row(
              spacing: 6,
              children: [
                for (var n = 0; n < count; n++)
                  CircleAvatar(
                    radius: 3.5,
                    backgroundColor: n == _at ? t.accent : t.line,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// What the state's own results hold that few remember, the most surprising
/// first.
List<String> _remember(List<ElectionResult> results) {
  if (results.isEmpty) return const [];
  String name(ElectionResult r, String code) => r.party(code)?.name ?? code;
  final facts = <String>[
    for (final r in results)
      if (r.largestParty != r.governmentParty)
        trf(
          r.party(r.largestParty)?.seats == null
              ? 'In {year}, {party} won the most seats, yet {minister} of {government} became chief minister.'
              : 'In {year}, {party} won the most seats ({n} of {total}), yet {minister} of {government} became chief minister.',
          {
            'year': '${r.year}',
            'party': name(r, r.largestParty),
            'n': '${r.party(r.largestParty)?.seats}',
            'total': '${r.totalSeats}',
            'minister': r.chiefMinister,
            'government': name(r, r.governmentParty),
          },
        ),
  ].take(2).toList();

  final contests = [
    for (final r in results)
      if (r.parties.length > 1) r,
  ];
  if (contests.isNotEmpty) {
    int gap(ElectionResult r) => r.parties[0].seats - r.parties[1].seats;
    final r = contests.reduce((a, b) => gap(b) < gap(a) ? b : a);
    facts.add(
      trf(
        gap(r) == 1
            ? 'The closest finish: in {year}, only one seat separated {party} ({n}) and {other} ({m}).'
            : 'The closest finish: in {year}, only {gap} seats separated {party} ({n}) and {other} ({m}).',
        {
          'year': '${r.year}',
          'gap': '${gap(r)}',
          'party': r.parties[0].name,
          'n': '${r.parties[0].seats}',
          'other': r.parties[1].name,
          'm': '${r.parties[1].seats}',
        },
      ),
    );
  }

  final full = [
    for (final r in results)
      if (r.parties.isNotEmpty) r,
  ];
  if (full.isNotEmpty) {
    double part(ElectionResult r) => r.parties[0].seats / r.totalSeats;
    final r = full.reduce((a, b) => part(b) > part(a) ? b : a);
    facts.add(
      trf('The biggest win: {party} took {n} of {total} seats in {year}.', {
        'party': r.parties[0].name,
        'n': '${r.parties[0].seats}',
        'total': '${r.totalSeats}',
        'year': '${r.year}',
      }),
    );
  }

  final since = results.map((r) => r.year).reduce(math.min);
  final ministers = <String, int>{};
  for (final r in results) {
    ministers[r.chiefMinister] = (ministers[r.chiefMinister] ?? 0) + 1;
  }
  final often = ministers.entries.reduce((a, b) => b.value > a.value ? b : a);
  if (often.value > 1) {
    facts.add(
      trf(
        '{minister} became chief minister after {n} of the {total} elections held since {since}.',
        {
          'minister': often.key,
          'n': '${often.value}',
          'total': '${results.length}',
          'since': '$since',
        },
      ),
    );
  }

  final short = [
    for (final r in full)
      if (r.parties[0].seats < r.majority) r,
  ].length;
  if (short > 0) {
    facts.add(
      trf(
        'In {n} of the {total} elections since {since}, no party won a majority on its own.',
        {'n': '$short', 'total': '${full.length}', 'since': '$since'},
      ),
    );
  }
  return facts;
}

/// Pre-Poll on the left, Post-Poll on the right, the chosen one filled.
class _PollToggle extends StatelessWidget {
  final _Tones tones;
  final int selected;
  final ValueChanged<int> onChanged;

  const _PollToggle({
    required this.tones,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: ShapeDecoration(
      color: tones.track,
      shape: const StadiumBorder(),
    ),
    child: Row(
      children: [
        for (final (i, label) in [tr('Pre-poll'), tr('Post-poll')].indexed)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == selected,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                    color: i == selected ? tones.strong : Colors.transparent,
                    shape: const StadiumBorder(),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  // A long state name shrinks rather than touch the edges.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // A new colour is laid out afresh, as a late font may
                      // have changed the measure.
                      key: ValueKey(i == selected),
                      style: _text(
                        23,
                        i == selected ? tones.onStrong : tones.ink,
                        FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The majority mark down the bars.
class _Dashes extends CustomPainter {
  final Color color;

  const _Dashes(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0.0; y < size.height; y += 12) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, math.min(7, size.height - y)),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// Every party of a poll, the largest share of the vote first, or as ranked by
/// seats where no vote was published. "Others" is last.
List<
  ({
    String party,
    String? vote,
    String? seats,
    double? share,
    num mid,
    num low,
    num top,
  })
>
_table(Poll poll) {
  PollSeats? find(List<PollSeats> list, String party) =>
      list.where((s) => s.party == party).firstOrNull;
  final seats = poll.partySeats.isNotEmpty ? poll.partySeats : poll.seats;
  // The vote leads the order only where it names every party with seats.
  final byVote =
      poll.shares.isNotEmpty &&
      seats.every((s) => find(poll.shares, s.party) != null);
  final names = byVote
      ? ([
          ...poll.shares,
        ]..sort((a, b) => b.low.compareTo(a.low))).map((s) => s.party).toList()
      // Party by party where published, not the alliances' totals.
      : poll.partySeats.isNotEmpty
      ? ([...poll.partySeats]..sort((a, b) => _mid(b).compareTo(_mid(a))))
            .map((s) => s.party)
            .toList()
      : rankedFigures(poll).map((s) => s.party).toList();
  if (names.remove('Others')) names.add('Others');
  return [
    for (final name in names)
      (
        party: name,
        vote: switch (find(poll.shares, name)) {
          final v? => '${pollRange(v)}%',
          null => null,
        },
        seats: switch (find(seats, name)) {
          final s? => pollRange(s),
          null => null,
        },
        share: byVote ? find(poll.shares, name)!.low / 100 : null,
        mid: switch (find(seats, name)) {
          final s? => _mid(s),
          null => 0,
        },
        low: find(seats, name)?.low ?? 0,
        top: find(seats, name)?.high ?? 0,
      ),
  ];
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "23 Nov 2026" as a date.
DateTime? pollDate(String? text) {
  final parts = text?.split(' ');
  if (parts == null || parts.length != 3) return null;
  final day = int.tryParse(parts[0]);
  final month = _months.indexOf(parts[1]) + 1;
  final year = int.tryParse(parts[2]);
  return day == null || month == 0 || year == null
      ? null
      : DateTime(year, month, day);
}

/// Providers name the opposition alliance two ways.
String _same(String party) => party == 'SP + Congress' ? 'INDIA' : party;

double _mid(PollSeats s) => (s.low + s.high) / 2;

/// Nobody is "ahead" when the next range reaches into the leader's, or, in a
/// poll of the vote, when the gap is within its margin of error.
bool tooClose(List<PollSeats> seats, Poll poll) =>
    seats.length > 1 &&
    (poll.voteOnly
        ? seats.first.low - seats[1].high <= (poll.marginOfError ?? 3)
        : seats[1].high >= seats.first.low);

/// Lines over the months, each ending in its latest figure.
class _Lines extends CustomPainter {
  final List<(Color, List<(int, double)>)> lines;
  final List<String> months;
  final Color grid;
  final TextStyle label;

  const _Lines(this.lines, this.months, this.grid, this.label);

  TextPainter _write(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final values = [
      for (final (_, points) in lines) ...points.map((p) => p.$2),
    ];
    if (values.isEmpty) return;
    final top = math.max(20, (values.reduce(math.max) / 20).ceil() * 20);
    const left = 36.0, right = 46.0, below = 28.0;
    final floor = size.height - below;
    double y(double v) => floor - v / top * (floor - 10);
    double x(int i) =>
        left + 8 + i / (months.length - 1) * (size.width - left - right - 8);
    for (var i = 0; i <= 4; i++) {
      final value = top * i / 4;
      canvas.drawLine(
        Offset(left, y(value)),
        Offset(size.width, y(value)),
        Paint()..color = grid,
      );
      final text = _write('${value.round()}', label);
      text.paint(canvas, Offset(0, y(value) - text.height / 2));
    }
    // Every month where they fit, else every other one.
    final step = (months.length / 4).ceil();
    for (var i = months.length - 1; i >= 0; i -= step) {
      final text = _write(months[i], label);
      final at = (x(i) - text.width / 2).clamp(0.0, size.width - text.width);
      text.paint(canvas, Offset(at, floor + 8));
    }
    // Each line's last figure, moved down where two would collide.
    final ends = [
      for (final (color, points) in lines)
        if (points.isNotEmpty) (color, points.last.$2),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    var under = 0.0;
    for (final (color, value) in ends) {
      final text = _write(
        '${value.round()}',
        label.copyWith(color: color, fontWeight: FontWeight.w800),
      );
      final at = math.max(under, y(value) - text.height / 2);
      text.paint(canvas, Offset(size.width - text.width, at));
      under = at + text.height;
    }
    for (final (color, points) in lines) {
      if (points.isEmpty) continue;
      final path = Path();
      for (final (i, (month, value)) in points.indexed) {
        i == 0
            ? path.moveTo(x(month), y(value))
            : path.lineTo(x(month), y(value));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5,
      );
      for (final (month, value) in points) {
        canvas.drawCircle(
          Offset(x(month), y(value)),
          5.5,
          Paint()..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}
