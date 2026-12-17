import 'package:flutter/material.dart';

import '../../../core/theme/app_typography.dart';
import '../data/watch_next_repository.dart';
import 'watch_details_sheet.dart';

/// The Watch Next tab: the week in India. Top picks (the best rated of what can
/// be watched now), this week on OTT (out now, and coming this week), new
/// episodes of web series, films in theatres, what is trending, hidden gems
/// (well rated, little watched) and the films coming soon. A title with enough
/// votes shows its rating; tapping one opens all its details
/// ([WatchDetailsSheet]).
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

  /// Today, as the page tells what is out from what is coming; tests set it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @override
  State<WatchNextView> createState() => _WatchNextViewState();
}

enum _Shelf {
  all('All', Icons.grid_view_rounded),
  picks('Top Picks', Icons.star_rounded),
  ott('OTT', Icons.live_tv_rounded),
  episodes('Series', Icons.video_library_outlined),
  theatres('In Theatres', Icons.confirmation_number_outlined),
  trending('Trending', Icons.local_fire_department_rounded),
  gems('Hidden Gems', Icons.diamond_outlined),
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
  Color get _placeholder => _dark ? const Color(0xFF12303D) : _edge;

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

  void _open(WatchFilm film) =>
      WatchDetailsSheet.show(context, film, WatchNextView.clock());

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
    final now = WatchNextView.clock();
    final ottOut = [
      for (final f in data.ott)
        if (!f.comingAfter(now)) f,
    ];
    final episodesOut = [
      for (final f in data.episodes)
        if (!f.comingAfter(now)) f,
    ];
    // Films and new seasons due on the services in the days ahead, soonest
    // first.
    final coming = [
      for (final f in [...data.ott, ...data.episodes])
        if (f.comingAfter(now)) f,
    ]..sort((a, b) => a.date.compareTo(b.date));
    // The best rated first, then what is new; each once.
    final seen = <String>{};
    final heroes = [
      for (final f in [
        ...data.picks,
        ...data.theatres,
        ...ottOut,
        ...episodesOut,
        ...data.soon,
      ])
        if (f.backdrop != null && seen.add('${f.kind}${f.id}')) f,
    ].take(5).toList();
    String? language(WatchFilm f) => f.languageNames.firstOrNull;
    return [
      if (heroes.isNotEmpty) ...[
        _heroes(heroes, now),
        const SizedBox(height: 7),
        _dots(heroes.length),
        const SizedBox(height: 9),
      ],
      _chips(),
      if (_shows(_Shelf.picks) && data.picks.isNotEmpty) ...[
        _title(
          '⭐',
          'Top Picks This Week',
          note: 'The best rated of what you can watch now',
        ),
        _pickRow(data.picks),
      ],
      if (_shows(_Shelf.ott) && (ottOut.isNotEmpty || coming.isNotEmpty)) ...[
        _title('📺', 'This Week on OTT'),
        if (ottOut.isNotEmpty) ...[
          _label('Out now'),
          _filmRow(ottOut, (f) => [f.provider, f.day].nonNulls.join(' · ')),
        ],
        if (coming.isNotEmpty) ...[
          _label('Coming this week'),
          _filmRow(
            coming,
            (f) => [f.episodeLabel, f.weekday, f.provider].nonNulls.join(' · '),
            width: 140,
          ),
        ],
      ],
      if (_shows(_Shelf.episodes) && episodesOut.isNotEmpty) ...[
        _title('🎞️', 'New Episodes'),
        _filmRow(
          episodesOut,
          (f) => [f.episodeLabel, f.provider].nonNulls.join(' · '),
        ),
      ],
      if (_shows(_Shelf.theatres) && data.theatres.isNotEmpty) ...[
        _title('🍿', 'In Theatres Now'),
        _filmRow(
          data.theatres,
          (f) => [f.day, language(f)].nonNulls.join(' · '),
        ),
      ],
      if (_shows(_Shelf.trending) && data.trending.isNotEmpty) ...[
        _title(
          '🔥',
          'Trending in India',
          note: 'Popular now on the streaming services',
        ),
        _filmRow(
          data.trending,
          (f) => [f.provider, language(f)].nonNulls.join(' · '),
        ),
      ],
      if (_shows(_Shelf.gems) && data.gems.isNotEmpty) ...[
        _title(
          '💎',
          'Hidden Gems You May Have Missed',
          note: 'Highly rated, little watched. New ones every day.',
        ),
        _filmRow(
          data.gems,
          (f) => [language(f), f.provider].nonNulls.join(' · '),
        ),
      ],
      if (_shows(_Shelf.soon) && data.soon.isNotEmpty) ...[
        _title('🎬', 'Coming Soon to Theatres'),
        _filmRow(data.soon, (f) => [f.day, language(f)].nonNulls.join(' · ')),
      ],
      _credits(),
    ];
  }

  /// TMDB's terms ask every app that shows its data to name it, with its logo
  /// and this notice; the streaming services come from JustWatch, through
  /// TMDB. The logo is the official one, on white as it is issued.
  Widget _credits() => Padding(
    key: const ValueKey('watch-credits'),
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Image.asset(
            'assets/credits/tmdb.png',
            height: 12,
            semanticLabel: 'TMDB',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'This product uses the TMDB API but is not endorsed or certified by '
          'TMDB. Where to watch: JustWatch.',
          textAlign: TextAlign.center,
          style: _text(_soft, 10.5),
        ),
      ],
    ),
  );

  Widget _heroes(List<WatchFilm> films, DateTime now) => AspectRatio(
    aspectRatio: 808 / 274,
    child: PageView(
      key: const ValueKey('watch-heroes'),
      onPageChanged: (i) => setState(() => _hero = i),
      children: [
        for (final film in films)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: _filmCard(
              film,
              808 / 274,
              radius: 16,
              big: true,
              line: [
                film.provider ??
                    (film.comingAfter(now)
                        ? 'In theatres ${film.day}'
                        : 'In theatres'),
                ...film.genres.take(2),
              ].join(' · '),
            ),
          ),
      ],
    ),
  );

  /// A film's picture with its name over the foot of it, and its rating in a
  /// corner where enough people rated it; tapped, it opens its details.
  Widget _filmCard(
    WatchFilm film,
    double ratio, {
    double radius = 12,
    bool big = false,
    String? line,
  }) {
    final url = film.wide;
    final rating = film.shownRating;
    final caption = line ?? film.day;
    return Semantics(
      button: true,
      label: [
        film.title,
        caption,
        if (rating != null) 'rated ${rating.toStringAsFixed(1)} out of 10',
      ].join(', '),
      excludeSemantics: true,
      onTap: () => _open(film),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: _placeholder),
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
              if (rating != null)
                Positioned(
                  left: 6,
                  top: 6,
                  child: _ratingBadge(rating, big: big),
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
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _text(const Color(0xFFE9DCD5), big ? 12 : 10.5),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: () => _open(film)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ratingBadge(double rating, {bool big = false}) => Container(
    padding: EdgeInsets.symmetric(horizontal: big ? 7 : 5, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xB3000000),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: big ? 15 : 12, color: WatchStars.gold),
        const SizedBox(width: 2),
        Text(
          rating.toStringAsFixed(1),
          style: _text(Colors.white, big ? 12.5 : 11, FontWeight.w800),
        ),
      ],
    ),
  );

  Widget _filmRow(
    List<WatchFilm> films,
    String Function(WatchFilm) line, {
    double width = 112,
  }) => SizedBox(
    height: 130,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: films.length,
      separatorBuilder: (_, _) => const SizedBox(width: 9),
      itemBuilder: (_, i) => SizedBox(
        width: width,
        child: _filmCard(films[i], width / 130, line: line(films[i])),
      ),
    ),
  );

  /// The picks as posters, each with its place, its stars and where to watch
  /// it.
  Widget _pickRow(List<WatchFilm> films) => SizedBox(
    height: 262,
    child: ListView.separated(
      key: const ValueKey('watch-picks-row'),
      scrollDirection: Axis.horizontal,
      itemCount: films.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, i) =>
          SizedBox(width: 132, child: _pickCard(films[i], i + 1)),
    ),
  );

  Widget _pickCard(WatchFilm film, int place) {
    final rating = film.shownRating;
    final where = film.provider ?? 'In theatres';
    final url = film.tall;
    return Semantics(
      button: true,
      label: [
        'Top pick $place',
        film.title,
        if (rating != null) 'rated ${rating.toStringAsFixed(1)} out of 10',
        where,
      ].join(', '),
      excludeSemantics: true,
      onTap: () => _open(film),
      child: InkWell(
        onTap: () => _open(film),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: _placeholder),
                    if (url != null)
                      Image.network(
                        url,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: WatchStars.gold,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$place',
                          style: _text(
                            const Color(0xFF1B1300),
                            12,
                            FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              film.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _text(_ink, 13, FontWeight.w800),
            ),
            if (rating != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  children: [
                    WatchStars(rating, size: 13),
                    const SizedBox(width: 4),
                    Text(
                      rating.toStringAsFixed(1),
                      style: _text(_ink, 12, FontWeight.w700),
                    ),
                  ],
                ),
              ),
            Text(
              [where, film.episodeLabel].nonNulls.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _text(_soft, 11),
            ),
          ],
        ),
      ),
    );
  }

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

  /// Spread across the page where they fit, else scrolled sideways: the chips
  /// shrunk to fit a phone would be too small to read.
  Widget _chips() => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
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

  Widget _title(String emoji, String title, {String? note}) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 12, 0, 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 17)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _text(_ink, 16, FontWeight.w800)),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(note, style: _text(_soft, 11.5)),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  /// A part of a shelf: "Out now", "Coming this week".
  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 4, 0, 6),
    child: Text(text, style: _text(_cyan, 12.5, FontWeight.w800)),
  );
}
