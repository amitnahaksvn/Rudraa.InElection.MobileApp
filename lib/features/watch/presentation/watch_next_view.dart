import 'package:flutter/material.dart';

import '../../../core/theme/app_typography.dart';
import '../data/watch_next_repository.dart';

/// The Watch Next tab: what is new in theatres and on OTT, and what is coming.
///
/// Only what the server has: TMDB's records for India, gathered by
/// Civix.LiveStream, with the posters in our own bucket (see
/// [WatchNextRepository]). Nothing is written into the app. Until the server has
/// any films, or where it cannot be reached, the page says so and can be
/// pulled down to ask again.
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

  /// What the server has; null while it is being asked, or when it has none.
  WatchNextData? _data;
  bool _loading = true;
  int _hero = 0;

  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _ink => _dark ? Colors.white : const Color(0xFF0B2233);
  Color get _soft => _dark ? const Color(0xFFA7BDCA) : const Color(0xFF55707F);
  Color get _cyan => _dark ? const Color(0xFF22E3EE) : const Color(0xFF07759A);
  Color get _edge => _dark ? const Color(0xFF15708A) : const Color(0xFFB9D5E1);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await WatchNextRepository.load();
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  bool _shows(_Shelf shelf) => _shelf == _Shelf.all || _shelf == shelf;

  TextStyle _text(Color color, double size, [FontWeight? weight]) =>
      AppTypography.body(
        color,
        size: size,
      ).copyWith(fontWeight: weight ?? FontWeight.w400, height: 1.25);

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return RefreshIndicator(
      onRefresh: _load,
      edgeOffset: widget.topInset,
      child: ListView(
        key: const ValueKey('watch-next'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, widget.topInset, 12, 28),
        children: [
          if (data != null)
            ..._films(data)
          else if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 120),
              child: Center(child: CircularProgressIndicator.adaptive()),
            )
          else
            _nothing(),
        ],
      ),
    );
  }

  Widget _nothing() => Padding(
    key: const ValueKey('watch-nothing'),
    padding: const EdgeInsets.only(top: 110),
    child: Column(
      children: [
        Icon(Icons.movie_filter_outlined, size: 44, color: _soft),
        const SizedBox(height: 12),
        Text(
          'No films to show right now',
          textAlign: TextAlign.center,
          style: _text(_ink, 16, FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'New releases appear here as they are announced. Pull down to try again.',
          textAlign: TextAlign.center,
          style: _text(_soft, 13),
        ),
      ],
    ),
  );

  List<Widget> _films(WatchNextData data) {
    // The first few films in theatres, or what is coming if none are.
    final heroes = [
      for (final f in [...data.theatres, ...data.soon, ...data.ott])
        if (f.backdrop != null) f,
    ].take(4).toList();
    return [
      if (heroes.isNotEmpty) ...[
        _heroes(heroes),
        const SizedBox(height: 7),
        _dots(heroes.length),
        const SizedBox(height: 9),
      ],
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

  Widget _heroes(List<WatchFilm> films) => AspectRatio(
    aspectRatio: 808 / 274,
    child: PageView(
      key: const ValueKey('watch-heroes'),
      onPageChanged: (i) => setState(() => _hero = i),
      children: [
        for (final film in films)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: _filmCard(film, 808 / 274, radius: 16, big: true),
          ),
      ],
    ),
  );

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

  Widget _dots(int count) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 4,
    children: [
      for (var i = 0; i < count; i++)
        Container(
          width: i == _hero ? 14 : 5,
          height: 5,
          decoration: BoxDecoration(
            color: i == _hero ? _cyan : _soft.withValues(alpha: 0.5),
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
}
