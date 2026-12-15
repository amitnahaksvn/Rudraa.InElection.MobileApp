import 'package:flutter/material.dart';

import '../../../core/theme/app_typography.dart';
import '../data/watch_next_repository.dart';

/// The Watch Next tab: what is new in theatres and on OTT, and what is coming.
///
/// The films come from the server (TMDB's records, posters in our own bucket,
/// see [WatchNextRepository]). Until it has any, or where it cannot be
/// reached, the page shows the sample data written into the app with the
/// artwork in `assets/watch/`. "This Week" and "Notify Me" do not do anything
/// yet.
class WatchNextView extends StatefulWidget {
  /// The room the header over the page takes.
  final double topInset;

  const WatchNextView({super.key, required this.topInset});

  @override
  State<WatchNextView> createState() => _WatchNextViewState();
}

enum _Shelf {
  all('All', Icons.grid_view_rounded),
  theatres('In Theatres', Icons.confirmation_number_outlined),
  ott('On OTT', Icons.live_tv_rounded),
  soon('Coming Soon', Icons.calendar_month_rounded);

  final String label;
  final IconData icon;
  const _Shelf(this.label, this.icon);
}

class _WatchNextViewState extends State<WatchNextView> {
  _Shelf _shelf = _Shelf.all;

  /// What the server has; null shows the sample page.
  WatchNextData? _data;

  @override
  void initState() {
    super.initState();
    WatchNextRepository.load().then((data) {
      if (mounted && data != null) setState(() => _data = data);
    });
  }

  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _ink => _dark ? Colors.white : const Color(0xFF0B2233);
  Color get _soft => _dark ? const Color(0xFFA7BDCA) : const Color(0xFF55707F);
  Color get _cyan => _dark ? const Color(0xFF22E3EE) : const Color(0xFF07759A);
  Color get _edge => _dark ? const Color(0xFF15708A) : const Color(0xFFB9D5E1);

  bool _shows(_Shelf shelf) => _shelf == _Shelf.all || _shelf == shelf;

  TextStyle _text(Color color, double size, [FontWeight? weight]) =>
      AppTypography.body(
        color,
        size: size,
      ).copyWith(fontWeight: weight ?? FontWeight.w400, height: 1.25);

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('watch-next'),
    padding: EdgeInsets.fromLTRB(12, widget.topInset, 12, 28),
    children: [
      _heading(),
      const SizedBox(height: 8),
      if (_data case final data?) ..._live(data) else ..._sample(),
    ],
  );

  List<Widget> _live(WatchNextData data) {
    final hero = data.theatres.firstWhere(
      (f) => f.backdrop != null,
      orElse: () => data.theatres.isNotEmpty
          ? data.theatres.first
          : (data.soon.isNotEmpty ? data.soon.first : data.ott.first),
    );
    return [
      _filmCard(hero, 808 / 274, radius: 16, big: true),
      const SizedBox(height: 7),
      _dots(),
      const SizedBox(height: 9),
      _chips(),
      if (_shows(_Shelf.theatres) && data.theatres.isNotEmpty) ...[
        _title('🍿', 'In Theatres Now'),
        _filmRow(data.theatres, (f) => f.day),
      ],
      if (_shows(_Shelf.ott) && data.ott.isNotEmpty) ...[
        _title('📺', 'New on OTT'),
        _filmRow(data.ott, (f) => '${f.provider ?? ''} · ${f.day}'),
      ],
      if (_shows(_Shelf.soon) && data.soon.isNotEmpty) ...[
        _title('🎬', 'Coming Soon'),
        _filmRow(data.soon, (f) => f.day),
      ],
    ];
  }

  /// A film's picture with its name over the foot of it.
  Widget _filmCard(
    WatchFilm film,
    double ratio, {
    double radius = 12,
    bool big = false,
    String? line,
  }) {
    final url = film.wide;
    return Semantics(
      image: true,
      label: '${film.title}, ${line ?? film.day}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: _dark ? const Color(0xFF12303D) : _edge),
              if (url != null)
                Image.network(
                  url,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xCC000000)],
                    stops: [0.45, 1],
                  ),
                ),
              ),
              Positioned(
                left: 8,
                right: 8,
                bottom: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      film.title,
                      maxLines: big ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(
                        Colors.white,
                        big ? 16 : 12,
                        FontWeight.w800,
                      ),
                    ),
                    Text(
                      line ?? film.day,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(const Color(0xFFE9DCD5), big ? 12 : 10.5),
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

  Widget _filmRow(List<WatchFilm> films, String Function(WatchFilm) line) =>
      SizedBox(
        height: 130,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: films.length,
          separatorBuilder: (_, _) => const SizedBox(width: 9),
          itemBuilder: (_, i) => SizedBox(
            width: 112,
            child: _filmCard(films[i], 112 / 130, line: line(films[i])),
          ),
        ),
      );

  List<Widget> _sample() => [
    _art('hero', 808 / 274, radius: 16),
    const SizedBox(height: 7),
    _dots(),
    const SizedBox(height: 9),
    _chips(),
    if (_shows(_Shelf.theatres)) ...[
      _title('🍿', 'In Theatres Now'),
      _posters(
        const ['khukri', 'thama', 'avatar'],
        253 / 216,
        const [
          'Khukri, Dec 20, UA',
          'Thama, Dec 20, UA',
          'Avatar: Fire and Ash, Dec 26, U/A',
        ],
      ),
    ],
    if (_shows(_Shelf.ott)) ...[
      _title('📺', 'New on OTT'),
      _posters(
        const ['crown', 'meera', 'panda'],
        253 / 189,
        const [
          'The Crown, Final Season, Netflix, Dec 21',
          'Meera, Prime Video, Dec 22',
          'Kung Fu Panda 4, Disney+ Hotstar, Dec 20',
        ],
      ),
    ],
    if (_shows(_Shelf.soon)) ...[_title('🎬', 'Coming Soon'), _comingSoon()],
  ];

  // The tab above already names the page.
  Widget _heading() => Row(
    children: [
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            'New in theatres • New on OTT • Coming soon',
            style: _text(_soft, 11),
          ),
        ),
      ),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: _edge),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_rounded, size: 14, color: _ink),
            const SizedBox(width: 6),
            Text('This Week', style: _text(_ink, 11.5, FontWeight.w600)),
            Icon(Icons.arrow_drop_down_rounded, size: 18, color: _ink),
          ],
        ),
      ),
    ],
  );

  /// A piece of the sample artwork, titles and all.
  Widget _art(String name, double ratio, {double radius = 12, String? label}) =>
      Semantics(
        image: true,
        label: label,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: AspectRatio(
            aspectRatio: ratio,
            child: Image.asset(
              'assets/watch/$name.jpg',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
      );

  Widget _dots() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 4,
    children: [
      for (var i = 0; i < 4; i++)
        Container(
          width: i == 0 ? 14 : 5,
          height: 5,
          decoration: BoxDecoration(
            color: i == 0 ? _cyan : _soft.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
    ],
  );

  Widget _chips() => LayoutBuilder(
    builder: (context, constraints) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 8,
          children: [for (final shelf in _Shelf.values) _chip(shelf)],
        ),
      ),
    ),
  );

  Widget _chip(_Shelf shelf) {
    final on = shelf == _shelf;
    final ink = on ? (_dark ? const Color(0xFF042230) : Colors.white) : _ink;
    return Material(
      color: on ? _cyan : Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: on ? _cyan : _edge)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('watch-${shelf.name}'),
        onTap: () => setState(() => _shelf = shelf),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Row(
            children: [
              Icon(shelf.icon, size: 16, color: on ? ink : _cyan),
              const SizedBox(width: 6),
              Text(shelf.label, style: _text(ink, 12, FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(String emoji, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 9, 0, 6),
    child: Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 17)),
        const SizedBox(width: 8),
        Expanded(child: Text(title, style: _text(_ink, 16, FontWeight.w800))),
      ],
    ),
  );

  Widget _posters(List<String> names, double ratio, List<String> labels) => Row(
    spacing: 9,
    children: [
      for (var i = 0; i < names.length; i++)
        Expanded(child: _art(names[i], ratio, label: labels[i])),
    ],
  );

  /// Dark in both themes, as the artwork it carries is.
  Widget _comingSoon() => Container(
    height: 80,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFF2A1206),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF8A4A22)),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/watch/pushpa.jpg', fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0x002A1206), Color(0xFF2A1206)],
                    stops: [0.8, 1],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pushpa 3',
                    style: _text(Colors.white, 13.5, FontWeight.w800),
                  ),
                  Text(
                    'In Theatres Jan 9',
                    style: _text(const Color(0xFFE9DCD5), 11.5),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFF22E3EE)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notifications_none_rounded,
                          size: 15,
                          color: Color(0xFF22E3EE),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Notify Me',
                          style: _text(
                            const Color(0xFF22E3EE),
                            11.5,
                            FontWeight.w700,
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
  );
}
