part of 'pulse_briefing_pages.dart';

// The government template: a parliament session, a Union Budget, a census.
// One badge and one cover for all three, and pages of their own:
//
//   parliament   Agenda & Schedule, Bills & Key Debates, Decisions & Outcomes
//   budget       Budget in Numbers, Taxes & Your Wallet, Sector Allocations
//   census       How It Works, Population & Data, Why It Matters
//
// Their words are in [EventBriefing], under the type.

enum _Government { parliament, budget, census }

/// The two series of the Budget's chart, told apart by any eye on the card's
/// dark ground.
const _inflow = Color(0xFF0FA3B5), _outflow = Color(0xFFC98500);

extension _GovernmentPages on _PulseBriefingPagesState {
  Widget _governmentPage(_Government kind, int page) => switch ((kind, page)) {
    (_Government.parliament, 1) => _schedulePage(),
    (_Government.parliament, 2) => _billsPage(),
    (_Government.parliament, _) => _trackerPage(),
    (_Government.budget, 1) => _numbersPage(),
    (_Government.budget, 2) => _taxesPage(),
    (_Government.budget, _) => _sectorsPage(),
    (_Government.census, 1) => _howItWorksPage(),
    (_Government.census, 2) => _populationPage(),
    (_Government.census, _) => _whyItMattersPage(),
  };

  // ---------------------------------------------------------- shared parts

  /// The stages of the thing, one after another; tapped, it explains them.
  Widget _roadmap() {
    final steps = _brief('roadmap').take(3).toList();
    final how = _brief('howTo').firstOrNull;
    return SizedBox(
      height: 80,
      child: _tap(
        onTap: how == null ? null : () => _open(how),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              for (final (i, step) in steps.indexed) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 18),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _cyan, width: 1.6),
                        ),
                        child: Icon(_icon(step.icon), color: _cyan, size: 21),
                      ),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          tr(step.title),
                          style: _sans(13, weight: FontWeight.w700),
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
    );
  }

  /// A date or its absence, in a cyan outline.
  Widget _pill(String text, {double most = 116}) => Container(
    constraints: BoxConstraints(maxWidth: most),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _cyan),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: _sans(12, color: _cyan, weight: FontWeight.w700),
      ),
    ),
  );

  /// [item] with the words under its title it has for now.
  BriefItem _saying(BriefItem item, String text, {String? image}) => BriefItem(
    item.icon,
    item.title,
    item.text.isEmpty ? text : item.text,
    detail: item.detail,
    image: item.image ?? image,
    points: item.points,
    url: item.url,
    about: item.about,
  );

  /// The official site, or the page the record names in its place.
  Widget _official({double height = 62, String? title}) {
    final item = _brief('records').firstOrNull;
    if (item == null) return const SizedBox.shrink();
    final url = _info.scheduleUrl ?? _text('learnMoreUrl') ?? item.url;
    return SizedBox(
      height: height,
      child: _row(
        title == null ? item : BriefItem(item.icon, title, ''),
        onTap: url == null ? () => _open(item) : () => _visit(url),
        end: const Icon(Icons.open_in_new_rounded, color: _cyan, size: 21),
      ),
    );
  }

  /// The stages with their dates, for the last page.
  Widget _milestones() {
    final stages = _brief('milestones').take(3).toList();
    final start = _budgetDay;
    return Container(
      height: 46.0 * stages.length + 6,
      decoration: _box(lit: true),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: Column(
        children: [
          for (final (i, stage) in stages.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 0.7, color: _edge),
            Expanded(
              child: Row(
                children: [
                  Icon(
                    stage.about == 'done'
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: _cyan,
                    size: 21,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr(stage.title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(14, weight: FontWeight.w600),
                    ),
                  ),
                  _pill(
                    stage.text.isNotEmpty
                        ? stage.text
                        : i == 0 && start != null
                        ? start
                        : tr('Awaited'),
                    most: 140,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The day the Budget is expected, once the record has it.
  String? get _budgetDay =>
      _government == _Government.budget && widget.dates.isNotEmpty
      ? widget.dates
      : null;

  // ------------------------------------------------------------ parliament

  /// The days the Houses sit: the session's weekdays, less the holidays its
  /// file names and the national ones.
  List<DateTime> get _sittings {
    final start = event.start, end = event.end;
    if (start == null || end == null || end.isBefore(start)) return const [];
    const holidays = {(1, 26), (8, 15), (10, 2), (12, 25)};
    final days = <DateTime>[];
    for (
      var day = DateUtils.dateOnly(start);
      !day.isAfter(end) && days.length < 120;
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final key = DateFormat('yyyy-MM-dd').format(day);
      final off =
          _info.offDays.contains(key) ||
          holidays.contains((day.month, day.day)) ||
          (day.weekday > DateTime.friday && !_info.sittingDays.contains(key));
      if (!off) days.add(day);
    }
    return days;
  }

  Widget _schedulePage() {
    final days = _sittings;
    // From today on; near the end, the last three.
    var from = days.indexWhere(
      (d) => !d.isBefore(_PulseBriefingPagesState._today),
    );
    if (from < 0) from = days.length;
    from = math.max(0, math.min(from, days.length - 3));
    final shown = [
      for (var i = from; i < math.max(days.length, 3) && i < from + 3; i++)
        (i, i < days.length ? days[i] : null),
    ];
    final business = _brief((_tabAt[1] ?? 0) == 0 ? 'business' : 'business2');
    String told(DateTime? day) =>
        day == null ? tr('Awaited') : DateFormat('EEE, d MMM').format(day);
    return _page(
      tr('Agenda & Schedule'),
      tr('Day-wise schedule and key business for the session.'),
      [
        _tabs(1, [tr('Lok Sabha'), tr('Rajya Sabha')]),
        const SizedBox(height: 11),
        _section(tr('Day-wise Schedule')),
        Container(
          height: 114,
          decoration: _box(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (row, (i, day)) in shown.indexed) ...[
                if (row > 0)
                  const Divider(height: 1, thickness: 0.7, color: _edge),
                Expanded(
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: () => _open(
                        BriefItem(
                          'calendar',
                          '${trf('Day {n}', {'n': '${i + 1}'})} – ${told(day)}',
                          tr(
                            'The list of business is published the evening before each sitting.',
                          ),
                          points: [
                            for (final a in _agenda)
                              if (a.day != null && a.day == day) a.text,
                          ],
                          url:
                              _info.scheduleUrl ??
                              _brief('records').firstOrNull?.url,
                          about: _match,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 16, right: 7),
                        child: Row(
                          children: [
                            Icon(
                              day != null &&
                                      day.isBefore(
                                        _PulseBriefingPagesState._today,
                                      )
                                  ? Icons.event_available_rounded
                                  : Icons.calendar_month_rounded,
                              color: _cyan,
                              size: 21,
                            ),
                            const SizedBox(width: 18),
                            Text(
                              trf('Day {n}', {'n': '${i + 1}'}),
                              style: _sans(14, weight: FontWeight.w700),
                            ),
                            Expanded(
                              child: Text(
                                '  –  ${told(day)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _sans(14, color: _soft),
                              ),
                            ),
                            _PulseBriefingPagesState._chevron,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: _gap),
        _section(tr('Agenda')),
        Expanded(
          child: _rows([
            for (final item in business.take(3)) _row(item),
          ], gap: 7),
        ),
        const SizedBox(height: _gap),
        _pageStory(1),
      ],
    );
  }

  static final _isPassed = RegExp(
    r'pass|assent|enact|law',
    caseSensitive: false,
  );
  static final _isNew = RegExp(r'introduc|tabled|listed', caseSensitive: false);

  /// The session's bills that stand at [title], where its file lists them.
  List<String>? _billsAt(String title) {
    if (_info.bills.isEmpty) return null;
    return [
      for (final bill in _info.bills)
        if (switch (title) {
          'Passed' => _isPassed.hasMatch(bill.status ?? ''),
          'Introduced' => _isNew.hasMatch(bill.status ?? ''),
          _ =>
            !_isPassed.hasMatch(bill.status ?? '') &&
                !_isNew.hasMatch(bill.status ?? ''),
        })
          bill.name,
    ];
  }

  BriefItem _withBills(BriefItem item) {
    final bills = _billsAt(item.title);
    return bills == null
        ? item
        : BriefItem(
            item.icon,
            item.title,
            '${bills.length}',
            detail: item.detail ?? item.text,
            points: bills,
            about: item.about,
          );
  }

  Widget _billsPage() {
    final debates = (_tabAt[2] ?? 0) == 1;
    return _page(
      tr('Bills & Key Debates'),
      tr('Legislative proposals and major areas of discussion in the session.'),
      [
        _tabs(2, [tr('Bills'), tr('Debates')]),
        const SizedBox(height: 11),
        Expanded(
          child: _rows([
            for (final item in _brief(debates ? 'debates' : 'bills').take(3))
              _row(item, photo: true),
          ]),
        ),
        const SizedBox(height: _gap),
        _section(tr('Bill Status')),
        _tiles([
          for (final item in _brief('status')) _withBills(item),
        ], height: 80),
        const SizedBox(height: _gap),
        _official(height: 52, title: tr('View official agenda')),
      ],
    );
  }

  Widget _trackerPage() {
    final tiles = [for (final t in _brief('tracker').take(4)) _withBills(t)];
    final how = _brief('howTo').firstOrNull;
    return _page(
      tr('Decisions & Outcomes'),
      tr('Track the progress of legislation and key outcomes of the session.'),
      [
        _section(tr('Bill Tracker')),
        Expanded(
          child: _rows([
            for (var row = 0; row < tiles.length; row += 2)
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 9,
                children: [
                  for (final item in tiles.skip(row).take(2))
                    Expanded(
                      child: _tap(
                        onTap: () => _open(item),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                          child: Row(
                            children: [
                              Icon(_icon(item.icon), color: _cyan, size: 29),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        tr(item.title),
                                        style: _sans(
                                          14.5,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Flexible(
                                      child: _fill(
                                        tr(item.text),
                                        _sans(12, color: _soft),
                                        most: 3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ]),
        ),
        const SizedBox(height: _gap),
        _section(tr('How a bill becomes law')),
        Semantics(
          button: true,
          child: GestureDetector(
            onTap: how == null ? null : () => _open(how),
            child: _process(_brief('process')),
          ),
        ),
        const SizedBox(height: _gap),
        _pageStory(3),
      ],
    );
  }

  // ---------------------------------------------------------------- Budget

  /// The years of the chart: what came in and what went out, in ₹ lakh crore.
  List<({String year, String kind, double? inflow, double? outflow})>
  get _years => [
    for (final y in _brief('years').take(5))
      if (y.text.split('|') case final parts)
        (
          year: y.title,
          kind: y.detail ?? '',
          inflow: double.tryParse(parts.first.trim()),
          outflow: parts.length < 2 ? null : double.tryParse(parts[1].trim()),
        ),
  ];

  Widget _numbersPage() {
    final awaited = tr('Awaited');
    return _page(
      tr('Budget in Numbers'),
      tr('The key figures, to be updated once the Budget is presented.'),
      [
        SizedBox(
          height: 104,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: [
              for (final item in _brief('numbers').take(3))
                Expanded(
                  child: _tap(
                    onTap: () => _open(item),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Icon(_icon(item.icon), color: _cyan, size: 27),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              tr(item.title),
                              style: _sans(14, weight: FontWeight.w700),
                            ),
                          ),
                          _pill(item.text.isEmpty ? awaited : item.text),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(child: _budgetChart()),
        const SizedBox(height: 10),
        if (_brief('deficit').firstOrNull case final item?)
          SizedBox(height: 82, child: _row(item)),
        const SizedBox(height: _gap),
        _pageStory(1),
      ],
    );
  }

  /// Revenue beside spending, year by year. Tapped, it opens as a list of the
  /// figures.
  Widget _budgetChart() {
    final years = _years;
    final most = [
      for (final y in years) ...[y.inflow ?? 0.0, y.outflow ?? 0.0],
    ].fold<double>(1, math.max);
    Widget key(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: _sans(12, color: _soft)),
      ],
    );
    Widget bar(double value, Color color) => Expanded(
      child: LayoutBuilder(
        builder: (context, room) => Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$value', style: _sans(11, height: 1.2)),
            ),
            const SizedBox(height: 2),
            Container(
              width: 22,
              height: math.max(room.maxHeight - 17, 0) * value / most,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final revenue = tr('Revenue'), spending = tr('Spending');
    return _tap(
      onTap: () => _open(
        BriefItem(
          'growth',
          tr('Revenue vs Spending'),
          tr(
            'In ₹ lakh crore. Revenue is what the Centre receives, leaving out borrowings.',
          ),
          points: [
            for (final y in years)
              y.inflow == null
                  ? '${y.year}: ${tr('Awaited')}'
                  : '${y.year} (${tr(y.kind)}): $revenue ${y.inflow}, $spending ${y.outflow}',
          ],
          about: 'deficit|revenue|spending|expenditure|capex',
          url: _brief('records').firstOrNull?.url,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr('Revenue vs Spending'),
                      style: _sans(15, weight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        key(_inflow, revenue),
                        const SizedBox(width: 12),
                        key(_outflow, spending),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Text(tr('₹ lakh crore'), style: _sans(11.5, color: _faint)),
            Expanded(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: _faint)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final y in years)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: y.inflow == null || y.outflow == null
                              ? Align(
                                  alignment: const Alignment(0, 0.6),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: _pill(tr('Awaited')),
                                  ),
                                )
                              : Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: 2,
                                  children: [
                                    bar(y.inflow!, _inflow),
                                    bar(y.outflow!, _outflow),
                                  ],
                                ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final y in years)
                  Expanded(
                    child: Column(
                      children: [
                        Text(y.year, style: _sans(12, weight: FontWeight.w700)),
                        Text(
                          tr(y.kind),
                          style: _sans(10.5, color: _faint, height: 1.2),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _taxesPage() {
    final business = (_tabAt[2] ?? 0) == 1;
    return _page(
      tr('Taxes & Your Wallet'),
      trf('Key tax areas to watch in {name}.', {'name': event.name}),
      [
        _tabs(2, [tr('Personal Tax'), tr('Business Tax')]),
        const SizedBox(height: 11),
        Expanded(
          child: _rows([
            for (final item in _brief(
              business ? 'business' : 'personal',
            ).take(3))
              _row(_saying(item, tr('Awaiting announcement')), photo: true),
          ]),
        ),
        const SizedBox(height: _gap),
        if (_brief('wallet').firstOrNull case final item?)
          SizedBox(height: 76, child: _row(item, lit: true)),
        const SizedBox(height: _gap),
        _pageStory(2),
      ],
    );
  }

  Widget _sectorsPage() => _page(
    tr('Sector Allocations & Impact'),
    tr('Focus areas of the Budget, to be detailed in the Budget speech.'),
    [
      Expanded(
        child: _rows([
          for (final item in _brief('sectors').take(4))
            _row(_saying(item, tr('Allocation details awaited')), photo: true),
        ]),
      ),
      const SizedBox(height: _gap),
      if (_brief('announcements').firstOrNull case final item?)
        SizedBox(height: 76, child: _row(item)),
      const SizedBox(height: 9),
      _official(height: 72),
    ],
  );

  // ---------------------------------------------------------------- census

  Widget _howItWorksPage() => _page(
    tr('How It Works'),
    tr('The census is a nationwide exercise, carried out in stages.'),
    [
      Expanded(
        child: _rows([
          for (final item in _brief('steps').take(3))
            _row(_saying(item, '', image: _image), photo: true),
        ]),
      ),
      const SizedBox(height: _gap),
      if (_brief('collected').firstOrNull case final item?)
        SizedBox(height: 90, child: _row(item, lit: true)),
      const SizedBox(height: _gap),
      _pageStory(1),
    ],
  );

  Widget _populationPage() {
    final before = (_tabAt[2] ?? 1) == 0;
    final last = _brief.line('lastYear') ?? '';
    final year = _name.$2 ?? '';
    final figures = _brief('figures').take(3).toList();
    return _page(
      tr('Population & Data'),
      tr('People, households and literacy, compared across censuses.'),
      [
        SizedBox(
          height: 158,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: [
              Expanded(
                child: Container(
                  decoration: _box(),
                  padding: const EdgeInsets.all(8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Semantics(
                        label: tr('Map of India'),
                        child: const _IndiaOutline(),
                      ),
                      const Align(
                        alignment: Alignment(-0.12, 0.05),
                        child: Icon(
                          Icons.groups_rounded,
                          color: _cyan,
                          size: 38,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _rows([
                  for (final item in figures)
                    _tap(
                      onTap: () => _open(
                        BriefItem(
                          item.icon,
                          item.title,
                          '$last: ${item.text}',
                          detail: item.detail,
                          about: item.about,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          children: [
                            Icon(_icon(item.icon), color: _cyan, size: 26),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      before ? item.text : tr(item.title),
                                      style: _sans(
                                        15,
                                        weight: FontWeight.w700,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      before
                                          ? '${tr(item.title)}, $last'
                                          : trf('{year} data awaited', {
                                              'year': year,
                                            }),
                                      style: _sans(11.5, color: _soft),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ], gap: 7),
              ),
            ],
          ),
        ),
        const SizedBox(height: 11),
        _tabs(2, [
          tr('Previous census'),
          year.isEmpty ? tr('This census') : year,
        ], initial: 1),
        const SizedBox(height: 9),
        SizedBox(
          height: 70,
          child: _row(
            BriefItem(
              'growth',
              tr('Census comparison'),
              before
                  ? [
                      for (final f in figures)
                        if (f.detail?.startsWith('2001') ?? false)
                          '${tr(f.title)} $last: ${f.text}, ${f.detail!.split('. ').first}',
                    ].join(' · ')
                  : tr(
                      'Detailed comparison will be available once the new data is released.',
                    ),
              points: [
                for (final f in figures)
                  '${tr(f.title)}, $last: ${f.text}. ${f.detail ?? ''}',
              ],
              about: 'data|population|census',
            ),
          ),
        ),
        const SizedBox(height: _gap),
        _section(tr('Explore census data')),
        Expanded(
          child: _rows([
            for (final item in _brief('explore').take(3)) _row(item),
          ], gap: 8),
        ),
      ],
    );
  }

  Widget _whyItMattersPage() {
    final guide = _brief('guidance').firstOrNull;
    final url = _text('learnMoreUrl') ?? guide?.url;
    final photo = _brief('photo').firstOrNull;
    return _page(
      tr('Why It Matters'),
      tr('Census data helps plan services and India’s future development.'),
      [
        Semantics(
          button: photo != null,
          child: GestureDetector(
            onTap: photo == null ? null : () => _open(photo),
            child: SizedBox(
              height: 100,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: _photo(photo?.image ?? _image),
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Expanded(
          child: _rows([
            for (final item in _brief('uses').take(4)) _row(item),
          ], gap: 7),
        ),
        const SizedBox(height: _gap),
        _section(tr('For citizens')),
        if (guide != null && url != null)
          SizedBox(
            height: 92,
            child: _row(
              guide,
              photo: true,
              lit: true,
              lines: 2,
              onTap: () => _visit(url),
              end: const Icon(
                Icons.open_in_new_rounded,
                color: _cyan,
                size: 21,
              ),
            ),
          ),
        if (_brief.line('privacy') case final words?)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 9, 8, 0),
            child: Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: _cyan,
                  size: 23,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    tr(words),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(12.5, color: _soft),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The country's outline, from the states of the app's own map.
class _IndiaOutline extends StatelessWidget {
  const _IndiaOutline();

  static final Future<List<StateShape>> _states = loadIndiaStates();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _states,
    builder: (context, snap) =>
        CustomPaint(painter: _OutlinePainter(snap.data ?? const [])),
  );
}

class _OutlinePainter extends CustomPainter {
  final List<StateShape> states;
  const _OutlinePainter(this.states);

  @override
  void paint(Canvas canvas, Size size) {
    if (states.isEmpty) return;
    final path = Path();
    for (final state in states) {
      for (final ring in state.rings) {
        // A degree east is shorter than a degree north this far from the
        // equator.
        path.addPolygon([
          for (final p in ring) Offset(p.dx * 0.925, -p.dy),
        ], true);
      }
    }
    final area = path.getBounds();
    final scale = math.min(size.width / area.width, size.height / area.height);
    final placed = path.transform(
      (Matrix4.translationValues(
        (size.width - area.width * scale) / 2 - area.left * scale,
        (size.height - area.height * scale) / 2 - area.top * scale,
        0,
      )..multiply(Matrix4.diagonal3Values(scale, scale, 1))).storage,
    );
    // Stroked all round and then covered, so that only the edge of the whole
    // is left, and no border between states.
    canvas
      ..drawPath(
        placed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeJoin = StrokeJoin.round
          ..color = _cyan,
      )
      ..drawPath(placed, Paint()..color = const Color(0xFF0B2C45))
      ..drawPath(
        placed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = const Color(0xFF0B2C45),
      );
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.states != states;
}
