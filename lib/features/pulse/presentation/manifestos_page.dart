part of 'election_outlook_pages.dart';

/// The parties' promises for the coming election, on one screen, on the same
/// grid as the polls. A party that has announced nothing says so; no figure,
/// date or file is shown that the party did not publish.
class ManifestosPage extends StatefulWidget {
  final String title;
  final String? url;

  /// The state's photograph, as on the polls page.
  final String? photo;
  final String fallback;

  /// When the vote is expected, as the event says it.
  final String? expected;

  const ManifestosPage({
    super.key,
    required this.title,
    this.url,
    this.photo,
    this.fallback = 'assets/pulse/election.jpg',
    this.expected,
  });

  @override
  State<ManifestosPage> createState() => _ManifestosPageState();
}

/// How far the head runs past the grid's sides.
const _edge = 60.0;
const _height = 1690.0;

/// The head's lower edge.
class _Dip extends CustomClipper<Path> {
  const _Dip();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 40)
    ..quadraticBezierTo(60, size.height - 6, 170, size.height - 10)
    ..lineTo(size.width, size.height - 4)
    ..lineTo(size.width, 0)
    ..close();

  @override
  bool shouldReclip(_Dip old) => false;
}

/// The design's colours: drawn light by day, and from the app's night colours
/// by night, so the cards never glare against a dark page.
class _Blue {
  final Color card, line, ink, soft, accent, tint;

  _Blue([AppColorScheme? night])
    : card = night?.surface ?? Colors.white,
      line = night?.border ?? const Color(0xFFE0ECFC),
      ink = night?.ink ?? const Color(0xFF07135C),
      soft = night?.inkSoft ?? const Color(0xFF3F4C75),
      accent = night?.accent ?? const Color(0xFF0B74E5),
      tint = night == null
          ? const Color(0xFFE6F1FE)
          : Color.alphaBlend(night.accentSoft, night.surface);
}

const _lift = [
  BoxShadow(color: Color(0x1F1565C0), blurRadius: 22, offset: Offset(0, 8)),
];

/// Topics a reader looks for, shown faded where a party has said nothing.
const _usual = [
  'Education',
  'Healthcare',
  'Jobs',
  'Farmers',
  'Housing',
  'Water & Infra',
  'Safety & Security',
  'Environment',
];

/// A party as the page names it.
String partyBrief(String party) => switch (party) {
  'Aam Aadmi Party' => 'AAP',
  'INC' || 'Indian National Congress' => 'Congress',
  'Bharatiya Janata Party' => 'BJP',
  'Shiromani Akali Dal' => 'SAD',
  'Samajwadi Party' => 'SP',
  'IND' => 'Others',
  'Bahujan Samaj Party' => 'BSP',
  'Azad Samaj Party (Kanshi Ram)' ||
  'Aazad Samaj Party (Kanshi Ram)' => 'ASP(KR)',
  _ => party,
};

typedef _Entry = ({String party, Manifesto? manifesto});

/// An icon and colour for a topic, by the words in its heading.
(IconData, Color) _topic(String title) {
  const blue = Color(0xFF1273D6), green = Color(0xFF129A63);
  final t = title.toLowerCase();
  bool has(String words) => RegExp('\\b($words)').hasMatch(t);
  if (has('educat|school|student')) return (Icons.menu_book_rounded, blue);
  if (has('health')) return (Icons.monitor_heart_rounded, green);
  if (has('job|youth|employ')) return (Icons.work_rounded, blue);
  if (has('farm|agri')) return (Icons.agriculture_rounded, green);
  if (has('hous|relief|rehab')) return (Icons.home_rounded, blue);
  if (has('water|infra|road')) return (Icons.water_drop_rounded, blue);
  if (has('law|peace|safety|secur')) return (Icons.verified_user_rounded, blue);
  if (has('green|environment|land')) return (Icons.eco_rounded, green);
  if (has('power|electric')) return (Icons.bolt_rounded, Color(0xFFE08A1E));
  if (has('women')) return (Icons.woman_rounded, Color(0xFFD6478A));
  if (has('pension|social|welfare')) return (Icons.groups_rounded, green);
  if (has('food')) return (Icons.restaurant_rounded, Color(0xFFE08A1E));
  if (has('sport')) return (Icons.sports_soccer_rounded, green);
  if (has('govern|econom|tax')) return (Icons.account_balance_rounded, blue);
  return (Icons.star_rounded, blue);
}

/// Up to [max] distinct promises: the headline points first, then each
/// topic's own, skipping any that say what one already chosen says. A point
/// is worded differently in a summary and in its topic ("…for every family",
/// "…for every household"), so words are compared, not the exact text.
List<String> manifestoHeadlines(Manifesto m, int max) {
  const filler = {
    'a',
    'an',
    'the',
    'of',
    'for',
    'to',
    'in',
    'on',
    'and',
    'every',
    'all',
    'by',
    'at',
    'with',
    'will',
    'be',
    'is',
    'are',
    'per',
    'from',
    'it',
    'its',
  };
  String stem(String w) {
    var r = w;
    if (r.length > 4 && r.endsWith('ed')) r = r.substring(0, r.length - 2);
    if (r.length > 3 && (r.endsWith('e') || r.endsWith('s'))) {
      r = r.substring(0, r.length - 1);
    }
    return r;
  }

  Set<String> words(String text) => {
    for (final w
        in text.toLowerCase().replaceAll(',', '').split(RegExp('[^a-z0-9₹]+')))
      if (w.isNotEmpty && !filler.contains(w)) stem(w),
  };

  final chosen = <String>[];
  final seen = <Set<String>>[];
  for (final point in [
    ...m.points,
    for (final topic in m.sections) ...topic.points,
  ]) {
    final w = words(point);
    final dup = seen.any((o) {
      final common = o.intersection(w).length;
      final small = o.length < w.length ? o.length : w.length;
      return small > 0 && common / small >= 0.7;
    });
    if (dup) continue;
    seen.add(w);
    chosen.add(point);
    if (chosen.length == max) break;
  }
  return chosen;
}

/// The topics of a manifesto, or its points as one where it has none.
List<({String title, List<String> points})> _topics(Manifesto m) =>
    m.sections.isNotEmpty
    ? m.sections
    : [(title: tr('Key promises'), points: m.points)];

class _ManifestosPageState extends State<ManifestosPage> {
  /// The reader's choice. Until there is one, the first with promises.
  String? _party;

  late Future<ElectionOutlook> _outlook = _load();
  late final Future<Map<String, String>> _logos = _partyLogos(widget.url);

  /// The latest past election, whose leading parties are listed.
  ElectionResult? _last;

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
        setState(() => _last = results.first);
      }
    } catch (_) {
      // Only the parties with promises are listed.
    }
  }

  String get _state {
    // The title arrives in the reader's language, so either ending is cut.
    final ending = tr('{state} manifestos').replaceAll('{state}', '').trim();
    return widget.title.replaceFirst(
      RegExp(' (manifestos|${RegExp.escape(ending)})\$', caseSensitive: false),
      '',
    );
  }

  String? get _year =>
      RegExp(r'20\d\d').firstMatch(widget.expected ?? '')?.group(0);

  /// Last time's four leading parties in the design's order, then any other
  /// with promises.
  List<_Entry> _entries(ElectionOutlook outlook) {
    final promised = {
      for (final m in outlook.manifestos) partyBrief(m.party): m,
    };
    final order = outlook.partyOrder;
    int rank(String p) => switch (order.indexOf(p)) {
      -1 => order.length,
      final i => i,
    };
    final main = [
      ...?_last?.parties
          .map((p) => partyBrief(p.abbreviation))
          .where((p) => p != 'Others')
          .take(4),
    ]..sort((a, b) => rank(a).compareTo(rank(b)));
    final chosen = outlook.manifestoParties;
    final names = <String>{
      if (chosen.isEmpty) ...main else ...chosen,
      ...promised.keys,
    };
    return [for (final n in names) (party: n, manifesto: promised[n])];
  }

  Widget _at(
    double left,
    double top,
    double width,
    double height,
    Widget child,
  ) => Positioned(
    left: left,
    top: top,
    width: width,
    height: height,
    child: child,
  );

  /// Navy with the state's picture, ending in a curve into the page.
  Widget _hero(double drop, ElectionOutlook? outlook) {
    Widget asset() => Image.asset(widget.fallback, fit: BoxFit.cover);
    // The data's picture of the state, then the event's, then the app's own.
    final photo = outlook?.heroImage ?? widget.photo;
    final picture = photo == null
        ? asset()
        : CachedNetworkImage(
            imageUrl: photo,
            fit: BoxFit.cover,
            errorWidget: (_, _, _) => asset(),
          );
    Widget fade(Alignment from, Alignment to, double by, Widget child) =>
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (box) => LinearGradient(
            begin: from,
            end: to,
            colors: const [Color(0x00000000), Color(0xFF000000)],
            stops: [0, by],
          ).createShader(box),
          child: child,
        );
    return _at(
      -_edge,
      0,
      _wide + _edge * 2,
      460 + drop,
      ClipPath(
        clipper: const _Dip(),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.bgDark, AppColors.accentSoftDark],
            ),
          ),
          child: Stack(
            children: [
              _at(
                440 + _edge,
                150 + drop,
                412 + _edge,
                310,
                fade(
                  Alignment.centerLeft,
                  Alignment.centerRight,
                  0.3,
                  fade(
                    Alignment.topCenter,
                    Alignment.bottomCenter,
                    0.22,
                    picture,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _box(
    _Blue t,
    List<Widget> children, {
    EdgeInsets padding = const EdgeInsets.all(20),
  }) => Container(
    padding: padding,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: t.card,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: t.line, width: 2),
      boxShadow: _lift,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  /// The parties an alliance is marked by, from the data of the page shown.
  Map<String, List<String>> _alliances = const {};

  /// The marks the page was last drawn with, for the details sheet.
  Map<String, String> _logoMap = const {};

  /// How much the page's grid is shrunk on this screen.
  double _canvas = 1;

  /// A party's mark: the data's own, else the results' logo, else initials.
  Widget _mark(String party, Map<String, String> logos, double size) {
    final own = logos['data:$party'];
    final fallback = _PartyMark(
      party,
      own == null ? logos : {...logos, party: own},
      size,
      alliances: _alliances,
    );
    if (own == null) return fallback;
    // The data's mark is cropped to a circle that it fills: its own art, with
    // no white box or padding round it.
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: CachedNetworkImage(
          imageUrl: own,
          fit: BoxFit.cover,
          placeholder: (_, _) => fallback,
          errorWidget: (_, _, _) => fallback,
        ),
      ),
    );
  }

  Widget _head(_Blue t, IconData icon, String text, {Widget? action}) =>
      SizedBox(
        height: 40,
        child: Row(
          children: [
            Icon(
              icon,
              size: 38,
              color: icon == Icons.star_rounded
                  ? const Color(0xFFFFB81C)
                  : t.accent,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(text, style: _serif(27, t.ink)),
              ),
            ),
            ?action,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final t = _Blue(Theme.of(context).brightness == Brightness.dark ? c : null);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: c.page,
        body: FutureBuilder(
          future: _outlook,
          builder: (context, snapshot) => FutureBuilder(
            future: _logos,
            builder: (context, logos) => LayoutBuilder(
              builder: (context, box) {
                final outlook = snapshot.connectionState == ConnectionState.done
                    ? snapshot.data
                    : null;
                final inset = MediaQuery.viewPaddingOf(context).top;
                // Clear of the menu's raised middle button.
                final foot = 14 + MediaQuery.paddingOf(context).bottom;
                var scale = box.maxWidth / _wide;
                final drop = math.max(0.0, inset / scale - 100);
                scale = math.min(
                  scale,
                  (box.maxHeight - foot) / (_height + drop),
                );
                _canvas = scale;
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: _wide * scale,
                    height: (_height + drop) * scale,
                    child: FittedBox(
                      child: SizedBox(
                        width: _wide,
                        height: _height + drop,
                        // Every size is fixed by the grid.
                        child: MediaQuery.withNoTextScaling(
                          child: Material(
                            type: MaterialType.transparency,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                _hero(drop, outlook),
                                ..._header(context, drop),
                                ..._page(
                                  c,
                                  t,
                                  drop,
                                  outlook,
                                  snapshot.hasError,
                                  logos.data ?? const {},
                                ),
                              ],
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
    );
  }

  List<Widget> _header(BuildContext context, double drop) => [
    _at(
      14,
      96 + drop,
      76,
      76,
      Align(
        alignment: Alignment.topLeft,
        child: AppBackButton(onPhoto: true, scale: _canvas),
      ),
    ),
    Positioned(
      left: 47,
      top: 186 + drop,
      child: Container(
        padding: const EdgeInsets.only(bottom: 8),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFF7FE6FF), width: 3),
          ),
        ),
        child: Text(
          [
            trf('{state} Assembly\nElection', {'state': _state}),
            ?_year,
          ].join(' '),
          style: _text(22, const Color(0xFFBFE8F0), FontWeight.w600),
        ),
      ),
    ),
    _at(
      112,
      100 + drop,
      620,
      68,
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(tr('Party Manifestos'), style: _serif(48, Colors.white)),
      ),
    ),
    _at(
      47,
      272 + drop,
      500,
      32,
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          trf('Promises for a Progressive {state}', {'state': _state}),
          style: _text(22, Colors.white),
        ),
      ),
    ),
  ];

  List<Widget> _page(
    AppColorScheme c,
    _Blue t,
    double drop,
    ElectionOutlook? outlook,
    bool failed,
    Map<String, String> logos,
  ) {
    double y(double v) => v + drop;
    if (outlook == null) {
      return [
        if (failed)
          _at(
            0,
            y(800),
            _wide,
            120,
            Center(
              child: TextButton(
                onPressed: () => setState(() => _outlook = _load()),
                child: Text(
                  tr('Could not load. Try again'),
                  style: _text(30, t.accent),
                ),
              ),
            ),
          )
        else
          _at(34, y(414), 784, 1264, const _Skeleton()),
      ];
    }
    _alliances = outlook.alliances;
    _partyColors = outlook.partyColors;
    // Marks the data carries win over the results'.
    logos = {
      ...logos,
      for (final e in outlook.partyLogos.entries) 'data:${e.key}': e.value,
    };
    _logoMap = logos;
    final entries = _entries(outlook);
    if (entries.isEmpty) {
      return [
        _at(
          34,
          y(608),
          784,
          200,
          _box(t, [
            Expanded(
              child: Center(
                child: Text(tr('No manifestos yet'), style: _serif(34, t.ink)),
              ),
            ),
          ]),
        ),
      ];
    }
    final chosen =
        entries.where((e) => e.party == _party).firstOrNull ??
        entries.where((e) => e.manifesto != null).firstOrNull ??
        entries.first;
    return [
      _at(
        744,
        y(96),
        76,
        76,
        // Its own context, so an iPad opens the sheet beside the button.
        Builder(
          builder: (context) => IconButton(
            tooltip: tr('Share'),
            padding: EdgeInsets.zero,
            onPressed: () => _share(context, chosen.manifesto),
            icon: const Icon(
              Icons.share_outlined,
              size: 42,
              color: Colors.white,
            ),
          ),
        ),
      ),
      _at(34, y(414), 784, 164, _chooser(t, entries, chosen, logos)),
      _at(34, y(598), 784, 580, _card(c, t, chosen, logos)),
      _at(34, y(1198), 784, 480, _promises(c, t, chosen)),
    ];
  }

  /// How many promises a party has made.
  int _count(_Entry e) => e.manifesto == null
      ? 0
      : _topics(e.manifesto!).fold(0, (sum, s) => sum + s.points.length);

  /// The parties, the chosen one ringed; a tap changes every block below.
  Widget _chooser(
    _Blue t,
    List<_Entry> entries,
    _Entry chosen,
    Map<String, String> logos,
  ) {
    final shown = entries.length.clamp(1, 5);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 11,
        children: [
          for (final e in entries)
            Semantics(
              button: true,
              selected: e == chosen,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _party = e.party),
                child: Container(
                  // Up to five share the row; part of a sixth shows more.
                  width: entries.length > 5
                      ? 145
                      : (784 - 11 * (shown - 1)) / shown,
                  height: 164,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: t.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: e == chosen ? const Color(0xFF2CB8FF) : t.line,
                      width: e == chosen ? 4 : 2,
                    ),
                    boxShadow: e == chosen
                        ? const [
                            BoxShadow(color: Color(0x802CB8FF), blurRadius: 16),
                          ]
                        : _lift,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _mark(e.party, logos, 80),
                      const SizedBox(height: 6),
                      Text(
                        e.party == 'Others' ? tr('Others') : e.party,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _text(20, t.ink, FontWeight.w700),
                      ),
                      Text(
                        switch (_count(e)) {
                          0 => tr('None yet'),
                          1 => tr('1 promise'),
                          final n => trf('{n} promises', {'n': '$n'}),
                        },
                        maxLines: 1,
                        style: _text(
                          17,
                          e.manifesto == null ? t.soft : t.accent,
                          FontWeight.w600,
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

  /// The chosen party: its name, its document and its first promises.
  Widget _card(AppColorScheme c, _Blue t, _Entry e, Map<String, String> logos) {
    final m = e.manifesto;
    final name =
        m?.party ??
        (e.party == 'ASP(KR)' ? 'Azad Samaj Party (Kanshi Ram)' : e.party);
    // The party's own document first, else where the promises were reported.
    final pdf = m?.pdf;
    final other = m?.website ?? m?.url;
    final link = pdf ?? other;
    final points = m == null ? const <String>[] : manifestoHeadlines(m, 10);
    return _box(t, padding: const EdgeInsets.all(14), [
      SizedBox(
        height: 132,
        child: Row(
          children: [
            const SizedBox(width: 12),
            _mark(e.party, logos, 132),
            const SizedBox(width: 30),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 36,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(name, style: _serif(30, t.ink)),
                    ),
                  ),
                  Text(
                    m?.summary ?? tr('Nothing announced yet.'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _text(17, t.soft).copyWith(height: 1.2),
                  ),
                  if (m?.releasedOn case final date?) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 3,
                      ),
                      decoration: ShapeDecoration(
                        color: t.tint,
                        shape: const StadiumBorder(),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_month_rounded,
                            size: 20,
                            color: t.accent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            m!.kind == 'Manifesto'
                                ? trf('Released: {date}', {'date': date})
                                : trf('Announced: {date}', {'date': date}),
                            style: _text(17, t.ink, FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // No document, no button: only a link there is to follow.
            if (link != null) ...[
              const SizedBox(width: 14),
              OutlinedButton(
                onPressed: () =>
                    openArticleUrl(context, url: link, source: name, colors: c),
                style: OutlinedButton.styleFrom(
                  fixedSize: const Size(200, 74),
                  padding: EdgeInsets.zero,
                  side: BorderSide(color: t.line, width: 2),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Text(
                        pdf != null ? tr('Download PDF') : tr('Read Source'),
                        style: _text(19, t.ink, FontWeight.w700),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        pdf != null
                            ? Icons.download_rounded
                            : Icons.open_in_new_rounded,
                        size: 22,
                        color: t.accent,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: t.tint,
            borderRadius: BorderRadius.circular(22),
          ),
          child: CustomPaint(
            painter: const _Crowd(),
            child: m == null
                ? Center(
                    child: Text(
                      tr('No manifestos yet'),
                      textAlign: TextAlign.center,
                      style: _text(22, t.soft),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        for (final half in [points.take(5), points.skip(5)])
                          if (half.isNotEmpty)
                            Expanded(
                              child: Column(
                                children: [
                                  for (var i = 0; i < 5; i++)
                                    Expanded(
                                      child: i < half.length
                                          ? _tick(t, half.elementAt(i))
                                          : const SizedBox(),
                                    ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
      // Where the ten points come from.
      if (m != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.info_outline_rounded, size: 20, color: t.soft),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                m.note ??
                    (m.pdf != null
                        ? tr("From the party's manifesto.")
                        : tr('Summarised from news reports.')),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _text(16, t.soft).copyWith(height: 1.15),
              ),
            ),
          ],
        ),
      ],
    ]);
  }

  /// The chosen party's promises as text, and a link that opens this page.
  Future<void> _share(BuildContext context, Manifesto? m) async {
    final origin = shareOrigin(context);
    final id = ManifestoLink.idOfFile(widget.url);
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: [
            trf('{state} party manifestos on {app}', {
              'state': _state,
              'app': kAppName,
            }),
            if (m != null) ...[
              '${m.party}:',
              for (final point in manifestoHeadlines(m, 5)) '• $point',
            ],
            if (id != null) ManifestoLink.share(id).toString(),
          ].join('\n'),
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Could not open the share sheet.'))),
      );
    }
  }

  Widget _tick(_Blue t, String point) => Row(
    children: [
      Icon(Icons.check_circle_rounded, size: 24, color: t.accent),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          point,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: _text(21, t.ink).copyWith(height: 1.05),
        ),
      ),
    ],
  );

  Widget _action(_Blue t, String label, VoidCallback? onTap) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Text('$label  →', style: _text(20, t.accent, FontWeight.w700)),
  );

  /// A tile for each topic; the eighth gathers the rest.
  Widget _promises(AppColorScheme c, _Blue t, _Entry e) {
    final m = e.manifesto;
    final topics = m == null
        ? const <({String title, List<String> points})>[]
        : _topics(m);
    // The same eight topics for every party, in the same places: lit where
    // the manifesto has a section on it, faded where it has none. What the
    // party says outside those eight takes the faded places, so that nothing
    // it said is left off; a last tile counts any that still do not fit.
    final place = [
      for (final u in _usual)
        topics.indexWhere((s) => _topic(s.title).$1 == _topic(u).$1),
    ];
    final extra = [
      for (var k = 0; k < topics.length; k++)
        if (!place.contains(k)) k,
    ];
    var next = 0;
    for (var s = 0; s < place.length && next < extra.length; s++) {
      if (place[s] < 0) place[s] = extra[next++];
    }
    final left = extra.length - next;
    Widget tile(int i) {
      final rest = left > 0 && i == 7;
      final at = rest ? -1 : place[i];
      final empty = at < 0 && !rest;
      final title = rest
          ? trf('{n} more', {'n': '${left + 1}'})
          : empty
          ? _usual[i]
          : topics[at].title;
      final (icon, topic) = rest
          ? (Icons.more_horiz_rounded, t.accent)
          : _topic(title);
      final color = empty ? t.soft.withValues(alpha: 0.45) : topic;
      return Material(
        color: Color.alphaBlend(color.withValues(alpha: 0.08), t.card),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: empty ? null : () => _details(c, m!, from: rest ? 0 : at),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 60, color: color),
                const SizedBox(height: 4),
                Text(
                  empty ? tr(title) : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: _text(
                    18,
                    empty ? color : t.ink,
                    FontWeight.w600,
                  ).copyWith(height: 1.15),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return _box(t, padding: const EdgeInsets.fromLTRB(14, 16, 14, 8), [
      _head(
        t,
        Icons.star_rounded,
        tr('Key Promises'),
        action: m == null
            ? null
            : _action(t, tr('View Details'), () => _details(c, m)),
      ),
      const SizedBox(height: 14),
      for (var row = 0; row < 2; row++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                for (var i = row * 4; i < row * 4 + 4; i++)
                  Expanded(child: tile(i)),
              ],
            ),
          ),
        ),
    ]);
  }

  Future<void> _sheet(
    AppColorScheme c,
    List<Widget> Function(BuildContext) children,
  ) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: c.surface,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.9,
      builder: (context, scroll) => SingleChildScrollView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children(context),
        ),
      ),
    ),
  );

  /// A small rounded label: the kind of document, its date, how much it holds.
  Widget _chip(AppColorScheme c, IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: c.surface2,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c.accent),
        const SizedBox(width: 5),
        Text(
          text,
          style: _sans(12, color: c.ink, weight: FontWeight.w700),
        ),
      ],
    ),
  );

  /// One topic: its icon and name, then each promise under it.
  Widget _topicCard(
    AppColorScheme c,
    ({String title, List<String> points}) topic,
  ) {
    final (icon, tone) = _topic(topic.title);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: tone),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  topic.title,
                  style: GoogleFonts.lora(
                    color: c.ink,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
              Text(
                '${topic.points.length}',
                style: _sans(12.5, color: c.inkSoft, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final point in topic.points)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: tone,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      point,
                      style: _sans(14, color: c.ink).copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// A way to the party's own words, drawn as a tile.
  Widget _source(
    BuildContext context,
    AppColorScheme c,
    IconData icon,
    String label,
    String url,
    String party,
  ) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Material(
      color: c.surface2,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            openArticleUrl(context, url: url, source: party, colors: c),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Icon(icon, size: 22, color: c.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: _sans(14, color: c.ink, weight: FontWeight.w700),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.inkFaint),
            ],
          ),
        ),
      ),
    ),
  );

  /// Every promise, topic by topic, from the tapped one on.
  Future<void> _details(AppColorScheme c, Manifesto m, {int from = 0}) {
    final topics = _topics(m);
    final promises = topics.fold<int>(0, (n, s) => n + s.points.length);
    return _sheet(
      c,
      (context) => [
        Row(
          children: [
            _mark(m.party, _logoMap, 56),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                m.party,
                style: GoogleFonts.lora(
                  color: c.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chip(c, Icons.description_rounded, m.kind),
            if (m.releasedOn case final on?)
              _chip(c, Icons.calendar_month_rounded, on),
            _chip(
              c,
              Icons.checklist_rounded,
              trf('{n} promises', {'n': '$promises'}),
            ),
          ],
        ),
        if (m.note case final note?) ...[
          const SizedBox(height: 12),
          Text(note, style: _sans(12.5, color: c.inkSoft)),
        ],
        for (final s in [...topics.skip(from), ...topics.take(from)])
          _topicCard(c, s),
        const SizedBox(height: 16),
        if (m.pdf case final link?)
          _source(
            context,
            c,
            Icons.picture_as_pdf_rounded,
            tr('Full manifesto (PDF)'),
            link,
            m.party,
          ),
        if (m.website case final link?)
          _source(
            context,
            c,
            Icons.language_rounded,
            tr('Party website'),
            link,
            m.party,
          ),
        if (m.url case final link?)
          _source(
            context,
            c,
            Icons.newspaper_rounded,
            tr('News report'),
            link,
            m.party,
          ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: c.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr(
                    'A summary of what the party says it will do. It is not an endorsement.',
                  ),
                  style: _sans(12, color: c.inkSoft),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Faint domes and a crowd with raised arms along the foot of the cover.
class _Crowd extends CustomPainter {
  const _Crowd();

  @override
  void paint(Canvas canvas, Size size) {
    final far = Paint()..color = const Color(0x0E2C7BD6);
    for (var x = 10.0, i = 0; x < size.width; x += 54, i++) {
      final high = 46.0 + (i * 37) % 50;
      final top = size.height - high - 30;
      canvas.drawRect(Rect.fromLTWH(x, top, 34, high + 30), far);
      canvas.drawCircle(Offset(x + 17, top), 17, far);
      canvas.drawRect(Rect.fromLTWH(x + 15.5, top - 30, 3, 16), far);
    }
    final near = Paint()..color = const Color(0x222C7BD6);
    final arm = Paint()
      ..color = near.color
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var x = 6.0, i = 0; x < size.width; x += 24, i++) {
      final y = size.height - 38 - (i * 13) % 18;
      canvas.drawCircle(Offset(x, y), 8, near);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 11, y + 9, 22, size.height - y),
          const Radius.circular(10),
        ),
        near,
      );
      if (i % 3 == 0) {
        canvas.drawLine(Offset(x + 8, y + 14), Offset(x + 17, y - 16), arm);
      }
    }
  }

  @override
  bool shouldRepaint(_Crowd old) => false;
}

/// The page's blocks in outline, breathing while the manifestos load.
class _Skeleton extends StatefulWidget {
  const _Skeleton();

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Held still for a reader who has turned motion off.
    MediaQuery.disableAnimationsOf(context)
        ? _breath.stop()
        : _breath.repeat(reverse: true);
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  bool get _night => Theme.of(context).brightness == Brightness.dark;

  Widget _bar(double width, double height, [double radius = 12]) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: _night ? civicColors(context).surface2 : const Color(0xFFE3EEFB),
      borderRadius: BorderRadius.circular(radius),
    ),
  );

  Widget _card(double height, Widget child) => Container(
    height: height,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _night ? civicColors(context).surface : Colors.white,
      borderRadius: BorderRadius.circular(26),
    ),
    child: FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_breath),
      child: child,
    ),
  );

  Widget _row(int count, Widget Function() cell) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [for (var i = 0; i < count; i++) Expanded(child: cell())],
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Loading manifestos'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        SizedBox(
          height: 164,
          child: _row(
            4,
            () => _card(
              164,
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 14,
                children: [_bar(62, 62, 31), _bar(90, 18)],
              ),
            ),
          ),
        ),
        _card(
          580,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 22,
            children: [
              Row(
                spacing: 24,
                children: [
                  _bar(112, 112, 56),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 14,
                    children: [_bar(320, 30), _bar(400, 18), _bar(220, 24)],
                  ),
                ],
              ),
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: _row(
                    2,
                    () => Center(child: _bar(double.infinity, 36)),
                  ),
                ),
            ],
          ),
        ),
        _card(
          460,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 18,
            children: [
              _bar(260, 32),
              for (var i = 0; i < 2; i++)
                Expanded(child: _row(4, () => _bar(0, 0, 18))),
            ],
          ),
        ),
      ],
    ),
  );
}
