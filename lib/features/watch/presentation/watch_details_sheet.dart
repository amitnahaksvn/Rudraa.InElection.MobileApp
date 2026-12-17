import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_typography.dart';
import '../data/watch_links.dart';
import '../data/watch_next_repository.dart';
import '../data/watchlist.dart';
import 'watch_trailer.dart';

/// Everything the server has about one film or series, in a sheet over the
/// Watch Next tab: its picture, its rating, where and when to watch it, the
/// languages it is in, the story, the cast and the people who made it, with
/// a link to it on its service, its trailer, played here in YouTube's own
/// player, and its page on TMDB.
class WatchDetailsSheet extends StatefulWidget {
  final WatchFilm film;

  /// Today, as the sheet tells what is out from what is coming.
  final DateTime now;
  final ScrollController? controller;

  const WatchDetailsSheet({
    super.key,
    required this.film,
    required this.now,
    this.controller,
  });

  /// Builds the player for a trailer's YouTube key. Tests put a stand-in
  /// here, as YouTube's player needs a device's WebView.
  @visibleForTesting
  static Widget Function(String videoKey) player = (videoKey) =>
      WatchTrailer(videoKey: videoKey);

  /// Opens an address the way [LaunchMode] says, and tells if it opened.
  /// Tests put a stand-in here.
  @visibleForTesting
  static Future<bool> Function(Uri url, LaunchMode mode) launch = (url, mode) =>
      launchUrl(url, mode: mode);

  /// The player's height on a sheet [width] wide: 16:9, and never under the
  /// 200 points YouTube asks for.
  static double playerHeight(double width) => math.max(width * 9 / 16, 200);

  /// Opens the sheet over [context]'s page; it can be dragged up to the full
  /// screen, and down or shut with its close button.
  static Future<void> show(BuildContext context, WatchFilm film, DateTime now) {
    final palette = _Palette.of(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.sheet,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        minChildSize: 0.5,
        maxChildSize: 1,
        builder: (_, controller) =>
            WatchDetailsSheet(film: film, now: now, controller: controller),
      ),
    );
  }

  @override
  State<WatchDetailsSheet> createState() => _WatchDetailsSheetState();
}

class _WatchDetailsSheetState extends State<WatchDetailsSheet> {
  /// The trailer is playing, at the top, where the picture was.
  bool _playing = false;

  /// The bar over the playing trailer, which holds what lay on the picture
  /// (the handle and the close button): nothing may lie on YouTube's player.
  static const _barHeight = 48.0;

  WatchFilm get film => widget.film;

  /// Starts the trailer at the top of the sheet, the details back at their
  /// start below it, so the player is in full view as it starts to play.
  void _play() {
    final controller = widget.controller;
    if (controller != null && controller.hasClients) controller.jumpTo(0);
    setState(() => _playing = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = _Palette.of(context);
    final trailer = _playing ? film.trailer : null;
    return LayoutBuilder(
      builder: (context, box) => CustomScrollView(
        key: const ValueKey('watch-details'),
        controller: widget.controller,
        slivers: [
          if (trailer != null)
            SliverPersistentHeader(
              pinned: true,
              delegate: _Pinned(
                height:
                    _barHeight + WatchDetailsSheet.playerHeight(box.maxWidth),
                child: Column(
                  children: [
                    _bar(context, p),
                    Expanded(
                      child: SizedBox(
                        key: const ValueKey('watch-player'),
                        width: double.infinity,
                        child: WatchDetailsSheet.player(trailer),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverToBoxAdapter(child: _header(context, p)),
          SliverToBoxAdapter(child: _details(context, p)),
        ],
      ),
    );
  }

  /// All but the picture: the title and facts, the rating, where and when,
  /// the languages, the story and the people, and the buttons.
  Widget _details(BuildContext context, _Palette p) {
    final f = film;
    final makers = f.creators.isNotEmpty ? f.creators : f.directors;
    final link = WatchLinks.of(f);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, _playing ? 14 : 4, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _titleRow(p),
          const SizedBox(height: 14),
          _watchlist(p),
          const SizedBox(height: 14),
          _rating(p),
          const SizedBox(height: 12),
          _where(p),
          if (link != null) ...[
            const SizedBox(height: 12),
            _watchOn(context, p, link),
          ],
          if (f.languageNames.isNotEmpty) ...[
            const SizedBox(height: 12),
            _languages(p),
          ],
          if (f.genres.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final genre in f.genres) _chip(genre, p)],
            ),
          ],
          if (f.overview != null) ...[
            _heading('Story', p),
            Text(f.overview!, style: _text(p.ink, 14).copyWith(height: 1.45)),
          ],
          if (f.cast.isNotEmpty) ...[
            _heading('Cast', p),
            Text(f.cast.join(', '), style: _text(p.ink, 13.5)),
          ],
          if (makers.isNotEmpty) ...[
            _heading(f.creators.isNotEmpty ? 'Created by' : 'Directed by', p),
            Text(makers.join(', '), style: _text(p.ink, 13.5)),
          ],
          const SizedBox(height: 20),
          _actions(context, p),
          const SizedBox(height: 16),
          Text(
            'Details from TMDB. Where to watch: JustWatch. '
            'Trailers from YouTube.',
            style: _text(p.soft, 11),
          ),
        ],
      ),
    );
  }

  /// The wide picture, fading into the sheet, with a handle and a close
  /// button over it, and a button in its middle that plays the trailer.
  Widget _header(BuildContext context, _Palette p) {
    final url = film.backdrop;
    return Stack(
      children: [
        if (url != null)
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: p.placeholder),
                Image.network(
                  url,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [p.sheet.withValues(alpha: 0), p.sheet],
                      stops: const [0.55, 1],
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          const SizedBox(height: 56),
        if (url != null && film.trailer != null)
          Positioned.fill(
            child: Center(
              child: IconButton(
                key: const ValueKey('watch-trailer-play'),
                tooltip: 'Play trailer',
                onPressed: _play,
                iconSize: 40,
                icon: const Icon(Icons.play_arrow_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0x8C000000),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(12),
                  side: const BorderSide(color: Color(0xB3FFFFFF), width: 1.5),
                ),
              ),
            ),
          ),
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(
            child: _handle(
              url != null
                  ? Colors.white.withValues(alpha: 0.75)
                  : p.soft.withValues(alpha: 0.5),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: _close(
            context,
            background: const Color(0x73000000),
            foreground: Colors.white,
          ),
        ),
      ],
    );
  }

  /// Over the playing trailer: the handle and the close button.
  Widget _bar(BuildContext context, _Palette p) => SizedBox(
    height: _barHeight,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(top: 8, child: _handle(p.soft.withValues(alpha: 0.5))),
        Positioned(
          right: 6,
          child: _close(context, background: p.placeholder, foreground: p.ink),
        ),
      ],
    ),
  );

  Widget _handle(Color color) => Container(
    width: 38,
    height: 4,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(2),
    ),
  );

  Widget _close(
    BuildContext context, {
    required Color background,
    required Color foreground,
  }) => IconButton(
    key: const ValueKey('watch-details-close'),
    tooltip: 'Close',
    onPressed: () => Navigator.of(context).pop(),
    icon: const Icon(Icons.close_rounded),
    style: IconButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
    ),
  );

  /// The poster beside the title, tagline and the plain facts: the
  /// certificate, film or series, year, length, seasons.
  Widget _titleRow(_Palette p) {
    final f = film;
    final facts = [
      f.isSeries ? 'Series' : 'Film',
      if (f.year.length == 4) f.year,
      if (f.length case final length?)
        f.isSeries ? '$length an episode' : length,
      if (f.isSeries && f.seasonCount != null)
        f.seasonCount == 1 ? '1 season' : '${f.seasonCount} seasons',
      if (f.isSeries && f.episodeCount != null) '${f.episodeCount} episodes',
    ];
    final poster = f.tall;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 92,
            height: 138,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: p.placeholder,
                  child: Icon(Icons.movie_outlined, color: p.soft),
                ),
                if (poster != null)
                  Image.network(
                    poster,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(f.title, style: _text(p.ink, 20, FontWeight.w800)),
              if (f.tagline != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    f.tagline!,
                    style: _text(
                      p.soft,
                      13,
                    ).copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (f.certificate != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: p.soft),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        f.certificate!,
                        style: _text(p.ink, 11.5, FontWeight.w700),
                      ),
                    ),
                  Text(facts.join(' · '), style: _text(p.soft, 12.5)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The watchlist's categories: a tap keeps the title in one or moves it
  /// there, and a tap on the one it is in takes it off.
  Widget _watchlist(_Palette p) => ValueListenableBuilder(
    valueListenable: Watchlist.entries,
    builder: (context, _, _) {
      final current = Watchlist.categoryOf(film);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            current == null ? 'Add to your watchlist' : 'On your watchlist',
            style: _text(p.soft, 12.5, FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final category in WatchCategory.values)
                _categoryChip(category, p, selected: current == category),
            ],
          ),
        ],
      );
    },
  );

  Widget _categoryChip(
    WatchCategory category,
    _Palette p, {
    required bool selected,
  }) => ChoiceChip(
    key: ValueKey('watchlist-${category.apiValue}'),
    selected: selected,
    showCheckmark: false,
    avatar: Icon(
      switch (category) {
        WatchCategory.want =>
          selected ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
        WatchCategory.watching =>
          selected
              ? Icons.play_circle_rounded
              : Icons.play_circle_outline_rounded,
        WatchCategory.watched =>
          selected
              ? Icons.check_circle_rounded
              : Icons.check_circle_outline_rounded,
      },
      size: 17,
      color: selected ? p.sheet : p.cyan,
    ),
    label: Text(category.label),
    labelStyle: _text(selected ? p.sheet : p.ink, 13, FontWeight.w700),
    selectedColor: p.cyan,
    backgroundColor: p.sheet,
    side: BorderSide(color: selected ? p.cyan : p.edge),
    onSelected: (_) => unawaited(
      selected ? Watchlist.remove(film) : Watchlist.put(film, category),
    ),
  );

  Widget _rating(_Palette p) {
    final rating = film.shownRating;
    if (rating == null) {
      return Row(
        children: [
          Icon(Icons.star_outline_rounded, size: 18, color: p.soft),
          const SizedBox(width: 6),
          Text(
            film.votes > 0 ? 'Too few ratings yet' : 'Not rated yet',
            style: _text(p.soft, 13),
          ),
        ],
      );
    }
    return Semantics(
      label:
          'Rated ${rating.toStringAsFixed(1)} out of 10 by ${film.votes} '
          'people on TMDB',
      excludeSemantics: true,
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          WatchStars(rating, size: 19),
          Text(
            '${rating.toStringAsFixed(1)}/10',
            style: _text(p.ink, 15, FontWeight.w800),
          ),
          Text('${film.votes} votes on TMDB', style: _text(p.soft, 12)),
        ],
      ),
    );
  }

  /// Where it is (a streaming service, or cinemas) and when: out now, the
  /// newest episode, or the day it comes.
  Widget _where(_Palette p) {
    final f = film;
    final coming = f.comingAfter(widget.now);
    final streaming = f.provider != null;
    final String when;
    if (coming) {
      when = [
        f.episodeLabel,
        streaming
            ? 'Streaming from ${f.weekday}'
            : 'In cinemas from ${f.fullDay}',
      ].nonNulls.join(' · ');
    } else if (!streaming) {
      when = 'In cinemas since ${f.day}';
    } else if (f.episodeLabel != null) {
      when = '${f.episodeLabel} out ${f.day}';
    } else {
      when = 'Streaming now';
    }
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: p.cyan.withValues(alpha: 0.13),
            border: Border.all(color: p.cyan.withValues(alpha: 0.55)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                streaming
                    ? Icons.live_tv_rounded
                    : Icons.confirmation_number_outlined,
                size: 16,
                color: p.cyan,
              ),
              const SizedBox(width: 6),
              Text(
                f.provider ?? 'Cinemas',
                style: _text(p.ink, 13, FontWeight.w800),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(when, style: _text(p.soft, 12.5))),
      ],
    );
  }

  Widget _languages(_Palette p) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Icons.translate_rounded, size: 17, color: p.cyan),
      const SizedBox(width: 8),
      Expanded(
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Languages: ',
                style: _text(p.soft, 13, FontWeight.w700),
              ),
              TextSpan(
                text: film.languageNames.join(', '),
                style: _text(p.ink, 13),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _chip(String text, _Palette p) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      border: Border.all(color: p.edge),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(text, style: _text(p.ink, 12)),
  );

  Widget _heading(String text, _Palette p) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Text(text, style: _text(p.ink, 15, FontWeight.w800)),
  );

  /// The button to the title on its service: the service's app when the
  /// phone has it, its website when not.
  Widget _watchOn(BuildContext context, _Palette p, Uri link) {
    final service = film.provider!;
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        key: const ValueKey('watch-on'),
        onPressed: () => _openService(context, link),
        icon: const Icon(Icons.live_tv_rounded, size: 19),
        label: Text(
          film.comingAfter(widget.now)
              ? 'Open in $service'
              : 'Watch on $service',
        ),
        style: FilledButton.styleFrom(
          backgroundColor: p.cyan,
          foregroundColor: p.sheet,
          padding: const EdgeInsets.symmetric(vertical: 12),
          textStyle: _text(p.sheet, 14.5, FontWeight.w800),
        ),
      ),
    );
  }

  Widget _actions(BuildContext context, _Palette p) {
    return Row(
      children: [
        if (film.trailer != null && !_playing) ...[
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey('watch-trailer'),
              onPressed: _play,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Watch trailer'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD62B2B),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('watch-tmdb'),
            onPressed: () => _open(context, film.tmdbUrl),
            icon: Icon(Icons.open_in_new_rounded, size: 18, color: p.cyan),
            label: Text(
              'More on TMDB',
              style: _text(p.ink, 13.5, FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: p.edge),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  /// TMDB, in its own app or the browser.
  static Future<void> _open(BuildContext context, String address) async {
    var opened = false;
    try {
      opened = await WatchDetailsSheet.launch(
        Uri.parse(address),
        LaunchMode.externalApplication,
      );
    } catch (_) {
      /* Said below. */
    }
    if (!opened && context.mounted) _couldNotOpen(context);
  }

  /// A service's [link]: in the service's app when the phone has it, as the
  /// app claims the address; on the service's website when it does not.
  static Future<void> _openService(BuildContext context, Uri link) async {
    for (final mode in [
      LaunchMode.externalNonBrowserApplication,
      LaunchMode.externalApplication,
    ]) {
      try {
        if (await WatchDetailsSheet.launch(link, mode)) return;
      } catch (_) {
        /* The website next, or said below. */
      }
    }
    if (context.mounted) _couldNotOpen(context);
  }

  static void _couldNotOpen(BuildContext context) =>
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Could not open the link. Please try again.'),
        ),
      );
}

/// The bar and the playing trailer, kept at the top of the sheet while the
/// details scroll under them.
class _Pinned extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  const _Pinned({required this.height, required this.child});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      SizedBox.expand(child: child);

  @override
  bool shouldRebuild(_Pinned old) => old.height != height || old.child != child;
}

/// A rating out of 10 as five stars, to the nearest half star.
class WatchStars extends StatelessWidget {
  final double rating;
  final double size;

  const WatchStars(this.rating, {super.key, this.size = 14});

  static const gold = Color(0xFFF5B301);

  @override
  Widget build(BuildContext context) {
    final halves = rating.clamp(0, 10).round();
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var star = 0; star < 5; star++)
            Icon(
              halves >= star * 2 + 2
                  ? Icons.star_rounded
                  : halves == star * 2 + 1
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
              size: size,
              color: gold,
            ),
        ],
      ),
    );
  }
}

TextStyle _text(Color color, double size, [FontWeight? weight]) =>
    AppTypography.body(
      color,
      size: size,
    ).copyWith(fontWeight: weight ?? FontWeight.w400, height: 1.3);

class _Palette {
  final bool dark;
  _Palette.of(BuildContext context)
    : dark = Theme.of(context).brightness == Brightness.dark;

  Color get ink => dark ? Colors.white : const Color(0xFF0B2233);
  Color get soft => dark ? const Color(0xFFA7BDCA) : const Color(0xFF55707F);
  Color get cyan => dark ? const Color(0xFF22E3EE) : const Color(0xFF07759A);
  Color get edge => dark ? const Color(0xFF15708A) : const Color(0xFFB9D5E1);
  Color get sheet => dark ? const Color(0xFF0B1C25) : Colors.white;
  Color get placeholder =>
      dark ? const Color(0xFF12303D) : const Color(0xFFDCEBF2);
}
