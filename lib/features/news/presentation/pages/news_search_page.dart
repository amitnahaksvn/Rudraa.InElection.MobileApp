import '../../../../core/widgets/app_back_button.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/loading_photo.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/script_fonts.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../widgets/source_avatars.dart';
import '../../../pulse/data/pulse_event.dart';
import 'article_page.dart';
import '../../../../core/utils/keyboard.dart';

/// Search across the whole news archive, matching headlines, tags, people,
/// organisations and summaries.
///
/// The server ranks matches (in Postgres, so a search never scans the feed
/// store). While a request is in flight - and if it fails - the stories already
/// loaded in the feed are filtered locally, so the screen answers as the reader
/// types. Server requests wait for a short pause in typing.
class NewsSearchPage extends StatefulWidget {
  final List<NewsArticle> articles;
  final AppColorScheme colors;
  final NewsRepository? repository;

  /// How long typing must pause before the server is asked.
  static const debounce = Duration(milliseconds: 400);

  const NewsSearchPage({
    super.key,
    required this.articles,
    required this.colors,
    this.repository,
  });

  @override
  State<NewsSearchPage> createState() => _NewsSearchPageState();
}

class _NewsSearchPageState extends State<NewsSearchPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late final NewsRepository _repository = widget.repository ?? NewsRepository();
  String _query = '';
  Timer? _debounce;

  /// Server results for [_serverQuery]; null until they arrive.
  List<NewsArticle>? _server;
  String? _serverQuery;
  String? _nextCursor;
  bool _loading = false;
  bool _loadingMore = false;
  bool _failed = false;
  _Sort _sort = _Sort.newest;

  /// What to try: Pulse's events and the stories' own events, all from the
  /// server's data. Empty until there are some.
  List<(String, IconData)> _terms = const [];

  /// Bumped per search, so a slow answer to an older query is dropped.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    _terms = _fromStories();
    _fromPulse();
  }

  /// The events the loaded stories are most about, trending ones first.
  List<(String, IconData)> _fromStories() {
    final weight = <String, int>{};
    for (final a in widget.articles) {
      final name = a.incidentName?.trim();
      if (name == null || name.isEmpty) continue;
      weight[name] = (weight[name] ?? 0) + (a.isTrending ? 2 : 1);
    }
    final ranked = weight.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in ranked.take(_most)) (e.key, Icons.trending_up_rounded),
    ];
  }

  /// Pulse's events lead the list: they are what the app is following.
  Future<void> _fromPulse() async {
    try {
      final events = await PulseEvent.load();
      if (!mounted || events.isEmpty) return;
      final seen = <String>{};
      final merged = <(String, IconData)>[
        for (final e in events)
          (
            e.title,
            e.isParliament
                ? Icons.account_balance_rounded
                : e.type == 'StateElection'
                ? Icons.how_to_vote_rounded
                : Icons.trending_up_rounded,
          ),
        ..._fromStories(),
      ].where((t) => seen.add(t.$1.toLowerCase())).take(_most).toList();
      setState(() => _terms = merged);
    } catch (_) {
      // The stories' own events stay.
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<NewsArticle> get _localResults {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return widget.articles
        .where(
          (a) =>
              a.title.toLowerCase().contains(q) ||
              a.summary.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  void _onChanged(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      _generation++;
      setState(() {
        _server = null;
        _serverQuery = null;
        _nextCursor = null;
        _loading = false;
        _failed = false;
      });
      return;
    }
    _debounce = Timer(NewsSearchPage.debounce, () => _search(value));
  }

  Future<void> _search(String value) async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await _repository.search(value);
      if (!mounted || generation != _generation) return;
      setState(() {
        _server = page.items;
        _serverQuery = value;
        _nextCursor = page.nextCursor;
        _loading = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _server = null;
        _serverQuery = null;
        _loading = false;
        _failed = true;
      });
    }
  }

  void _maybeLoadMore() {
    if (!_scroll.hasClients || _loadingMore || _loading) return;
    if (_nextCursor == null || _serverQuery == null) return;
    if (_scroll.position.extentAfter > 600) return;
    _loadMore();
  }

  Future<void> _loadMore() async {
    final generation = _generation;
    final query = _serverQuery!;
    setState(() => _loadingMore = true);
    try {
      final page = await _repository.search(query, before: _nextCursor);
      if (!mounted || generation != _generation) return;
      final seen = {for (final a in _server!) a.id};
      setState(() {
        _server = [..._server!, ...page.items.where((a) => seen.add(a.id))];
        _nextCursor = page.nextCursor;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      // Stop paging; what is shown stays.
      setState(() {
        _nextCursor = null;
        _loadingMore = false;
      });
    }
  }

  /// Searches for [term] at once, as when a suggestion is tapped.
  void _use(String term) {
    _controller.value = TextEditingValue(
      text: term,
      selection: TextSelection.collapsed(offset: term.length),
    );
    setState(() => _query = term);
    _debounce?.cancel();
    _search(term);
  }

  /// The words the loaded stories use, for a "Did you mean" on a misspelling.
  Set<String> get _vocabulary {
    final out = <String>{};
    final pattern = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);
    for (final (term, _) in _terms) {
      for (final word in term.toLowerCase().split(pattern)) {
        if (word.length >= 3) out.add(word);
      }
    }
    for (final a in widget.articles) {
      for (final text in [a.title, ?a.incidentName, ...a.tags]) {
        for (final word in text.toLowerCase().split(
          RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true),
        )) {
          if (word.length >= 3) out.add(word);
        }
      }
    }
    return out;
  }

  /// [query] with each word that is not a known word swapped for the nearest
  /// known one, or null where nothing would change.
  String? get _suggestion {
    final known = _vocabulary;
    var changed = false;
    final words = _query.trim().toLowerCase().split(RegExp(r'\s+'));
    final fixed = [
      for (final word in words)
        if (word.length < 3 || known.contains(word))
          word
        else
          () {
            String? best;
            var bestDistance = word.length <= 5 ? 2 : 3;
            for (final other in known) {
              if ((other.length - word.length).abs() >= bestDistance) continue;
              final d = _distance(word, other);
              if (d < bestDistance) {
                bestDistance = d;
                best = other;
              }
            }
            if (best != null) changed = true;
            return best ?? word;
          }(),
    ];
    return changed ? fixed.join(' ') : null;
  }

  List<NewsArticle> _ordered(List<NewsArticle> list) {
    if (_sort == _Sort.relevant) return list;
    final copy = [...list];
    copy.sort((a, b) {
      final x = a.displayTime, y = b.displayTime;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return y.compareTo(x);
    });
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hasQuery = _query.trim().isNotEmpty;
    // The server's answer once it has one for what is typed now; until then
    // (and if it failed) the loaded feed's matches.
    final showingServer = _server != null && _serverQuery == _query;
    final results = _ordered(showingServer ? _server! : _localResults);
    final waiting = !showingServer && !_failed && _query.trim().length >= 2;

    final Widget body;
    if (!hasQuery) {
      body = _StartView(
        dark: dark,
        colors: colors,
        terms: _terms,
        onPick: _use,
      );
    } else if (results.isEmpty) {
      body = waiting || _loading
          ? const SizedBox.shrink()
          : _NoResultsView(
              terms: _terms,
              dark: dark,
              colors: colors,
              query: _query.trim(),
              failed: _failed,
              suggestion: _failed ? null : _suggestion,
              onPick: _use,
            );
    } else {
      body = _ResultsView(
        colors: colors,
        dark: dark,
        controller: _scroll,
        query: _query.trim(),
        results: results,
        more: showingServer && _nextCursor != null,
        loadingMore: showingServer && _loadingMore,
        sort: _sort,
        onSort: (value) => setState(() => _sort = value),
      );
    }

    return Scaffold(
      backgroundColor: colors.page,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Row(
                children: [
                  const AppBackButton(),
                  const SizedBox(width: 12),
                  Expanded(child: _searchField(colors, dark, hasQuery)),
                ],
              ),
            ),
            SizedBox(
              height: 3,
              child: _loading
                  ? LinearProgressIndicator(
                      minHeight: 2,
                      color: colors.accent,
                      backgroundColor: Colors.transparent,
                    )
                  : null,
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  /// The pill the reader types in.
  Widget _searchField(AppColorScheme colors, bool dark, bool hasQuery) =>
      Container(
        height: 52,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: colors.border.withValues(alpha: 0.7)),
          boxShadow: [
            BoxShadow(
              color: (dark ? Colors.black : colors.accent).withValues(
                alpha: dark ? 0.35 : 0.10,
              ),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.only(left: 16, right: 4),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: 24, color: colors.inkSoft),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                onTapOutside: dismissKeyboard,
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                style: _sans(colors.ink, 15),
                cursorColor: colors.accent,
                onChanged: _onChanged,
                onSubmitted: (v) {
                  _debounce?.cancel();
                  if (v.trim().length >= 2) _search(v);
                },
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  hintText: tr('Search news, people, places'),
                  hintStyle: _sans(colors.inkFaint, 15),
                ),
              ),
            ),
            if (hasQuery)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 22),
                color: colors.inkSoft,
                onPressed: () {
                  _controller.clear();
                  _onChanged('');
                },
              ),
          ],
        ),
      );
}

/// The app's story headline and heading face: Lora, as on the saved stories
/// and on Pulse.
TextStyle _serif(
  Color color,
  double size, {
  FontWeight w = FontWeight.w700,
  double h = 1.2,
}) => GoogleFonts.lora(color: color, fontSize: size, fontWeight: w, height: h);

/// The app's label and body face: Public Sans, as on the saved stories.
TextStyle _sans(
  Color color,
  double size, {
  FontWeight w = FontWeight.w500,
  double? h,
}) => GoogleFonts.publicSans(
  color: color,
  fontSize: size,
  fontWeight: w,
  height: h,
);

/// How many terms to offer.
const _most = 8;

enum _Sort { newest, relevant }

/// How many single-letter changes turn [a] into [b].
int _distance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final row = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      row[j] = math.min(
        math.min(row[j - 1] + 1, previous[j] + 1),
        previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1),
      );
    }
    previous = row;
  }
  return previous[b.length];
}

/// [terms] as chips that wrap onto as many rows as they need; a label too long
/// for a row is cut short.
Widget _chipRows(
  List<(String, IconData)> terms,
  AppColorScheme colors,
  bool dark,
  void Function(String term) onPick,
) => LayoutBuilder(
  builder: (context, box) => Wrap(
    spacing: 8,
    runSpacing: 10,
    children: [
      for (final (term, icon) in terms)
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: box.maxWidth),
          child: _TermChip(
            label: term,
            icon: icon,
            colors: colors,
            dark: dark,
            onTap: () => onPick(term),
          ),
        ),
    ],
  ),
);

/// A rounded pill with an icon, for a search to try.
class _TermChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final AppColorScheme colors;
  final bool dark;
  final VoidCallback onTap;
  final bool strong;

  const _TermChip({
    required this.label,
    required this.colors,
    required this.dark,
    required this.onTap,
    this.icon,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    final tone = colors.accent;
    return Material(
      color: strong
          ? tone.withValues(alpha: dark ? 0.22 : 0.14)
          : colors.surface.withValues(alpha: dark ? 0.9 : 0.95),
      shape: StadiumBorder(
        side: BorderSide(
          color: strong
              ? Colors.transparent
              : colors.border.withValues(alpha: 0.8),
        ),
      ),
      elevation: strong ? 0 : 1.5,
      shadowColor: (dark ? Colors.black : colors.accent).withValues(
        alpha: 0.18,
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: tone),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    strong ? tone : colors.ink,
                    12,
                    w: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The page before anything is typed.
class _StartView extends StatelessWidget {
  final bool dark;
  final AppColorScheme colors;
  final List<(String, IconData)> terms;
  final void Function(String term) onPick;

  const _StartView({
    required this.dark,
    required this.colors,
    required this.terms,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: math.min(220, box.maxHeight * 0.34),
          child: IgnorePointer(child: _Skyline(colors: colors)),
        ),
        // Not scrollable: the picture takes whatever height is left, and the
        // words and terms below it shrink to fit if the keyboard is up.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 230),
                  child: _SearchHero(colors: colors, found: true),
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * 0.62),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: box.maxWidth - 32,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr('Search for what matters'),
                          textAlign: TextAlign.center,
                          style: _serif(colors.ink, 22),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          tr(
                            'Find the latest news, people, places and more in Civix',
                          ),
                          textAlign: TextAlign.center,
                          style: _sans(colors.inkSoft, 13.5, h: 1.4),
                        ),
                        if (terms.length >= 2) ...[
                          const SizedBox(height: 26),
                          _TryCard(
                            dark: dark,
                            colors: colors,
                            title: tr('Try searching for'),
                            terms: terms.take(6).toList(),
                            onPick: onPick,
                          ),
                        ],
                      ],
                    ),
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

/// A bordered card of terms to try.
class _TryCard extends StatelessWidget {
  final bool dark;
  final AppColorScheme colors;
  final String title;
  final List<(String, IconData)> terms;
  final void Function(String term) onPick;

  const _TryCard({
    required this.dark,
    required this.colors,
    required this.title,
    required this.terms,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
    decoration: BoxDecoration(
      color: colors.surface.withValues(alpha: dark ? 0.85 : 0.92),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: colors.border.withValues(alpha: 0.9)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _serif(colors.ink, 15)),
        const SizedBox(height: 12),
        _chipRows(terms, colors, dark, onPick),
      ],
    ),
  );
}

/// The page for a search that found nothing (or could not be made).
class _NoResultsView extends StatelessWidget {
  final bool dark;
  final AppColorScheme colors;
  final String query;
  final bool failed;
  final String? suggestion;
  final List<(String, IconData)> terms;
  final void Function(String term) onPick;

  const _NoResultsView({
    required this.terms,
    required this.dark,
    required this.colors,
    required this.query,
    required this.failed,
    required this.suggestion,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final elsewhere = terms
        .where((t) => t.$1.toLowerCase() != query.toLowerCase())
        .take(4)
        .toList();
    return LayoutBuilder(
      builder: (context, box) => Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: math.min(200, box.maxHeight * 0.3),
            child: IgnorePointer(
              child: Opacity(opacity: 0.6, child: _Skyline(colors: colors)),
            ),
          ),
          SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                child: Column(
                  children: [
                    SizedBox(
                      height: math.min(230, box.maxHeight * 0.3),
                      child: _SearchHero(colors: colors, found: false),
                    ),
                    Text(
                      failed
                          ? tr('Search is unavailable')
                          : tr('No results found'),
                      textAlign: TextAlign.center,
                      style: _serif(colors.ink, 24),
                    ),
                    const SizedBox(height: 8),
                    if (failed)
                      Text(
                        tr(
                          'Search is unavailable right now. Check your connection and try again.',
                        ),
                        textAlign: TextAlign.center,
                        style: _sans(colors.inkSoft, 13.5),
                      )
                    else
                      Text.rich(
                        TextSpan(
                          text: '${tr('No stories match')} “',
                          children: [
                            TextSpan(
                              text: query,
                              style: TextStyle(
                                color: colors.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const TextSpan(text: '”.'),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: _sans(colors.inkSoft, 14),
                      ),
                    if (suggestion != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
                        decoration: BoxDecoration(
                          color: colors.surface.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: colors.border.withValues(alpha: 0.9),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${tr('Did you mean:')} ',
                              style: _sans(colors.inkSoft, 13.5),
                            ),
                            _TermChip(
                              label: suggestion!,
                              colors: colors,
                              dark: dark,
                              strong: true,
                              onTap: () => onPick(suggestion!),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    _tips(),
                    if (elsewhere.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 10),
                          child: Text(
                            tr('Try something else'),
                            style: _serif(colors.ink, 15),
                          ),
                        ),
                      ),
                      _chipRows(elsewhere, colors, dark, onPick),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tips() {
    final tone = colors.accent;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: dark ? 0.55 : 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border.withValues(alpha: 0.9)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Icon(Icons.lightbulb_outline_rounded, size: 38, color: tone),
          ),
          Container(
            width: 1,
            height: 78,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: colors.border,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Search tips'), style: _serif(colors.ink, 15)),
                const SizedBox(height: 4),
                for (final tip in [
                  tr('Check the spelling of names or places'),
                  tr('Try a shorter or different keyword'),
                  tr('Use broader terms (e.g. “Nawab”, “Hyderabad”)'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('•  ', style: _sans(colors.inkSoft, 12)),
                        Expanded(
                          child: Text(
                            tip,
                            style: _sans(colors.inkSoft, 12, h: 1.3),
                          ),
                        ),
                      ],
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

/// The matches: how many, how they are ordered, and a card for each.
class _ResultsView extends StatelessWidget {
  final AppColorScheme colors;
  final bool dark;
  final ScrollController controller;
  final String query;
  final List<NewsArticle> results;
  final bool more, loadingMore;
  final _Sort sort;
  final ValueChanged<_Sort> onSort;

  const _ResultsView({
    required this.colors,
    required this.dark,
    required this.controller,
    required this.query,
    required this.results,
    required this.more,
    required this.loadingMore,
    required this.sort,
    required this.onSort,
  });

  @override
  Widget build(BuildContext context) {
    final count = '${results.length}${more ? '+' : ''}';
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
      itemCount: results.length + 1 + (loadingMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    trf(
                      results.length == 1 && !more
                          ? '{count} article for “{query}”'
                          : '{count} articles for “{query}”',
                      {'count': count, 'query': query},
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _serif(colors.ink, 16),
                  ),
                ),
                PopupMenuButton<_Sort>(
                  initialValue: sort,
                  onSelected: onSort,
                  color: colors.surface,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: _Sort.newest,
                      child: Text(tr('Newest')),
                    ),
                    PopupMenuItem(
                      value: _Sort.relevant,
                      child: Text(tr('Best match')),
                    ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 2, 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          sort == _Sort.newest
                              ? tr('Newest')
                              : tr('Best match'),
                          style: _sans(colors.ink, 14, w: FontWeight.w600),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 22,
                          color: colors.ink,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        if (i > results.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _ResultCard(
            article: results[i - 1],
            colors: colors,
            dark: dark,
          ),
        );
      },
    );
  }
}

class _ResultCard extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final bool dark;

  const _ResultCard({
    required this.article,
    required this.colors,
    required this.dark,
  });

  /// The story's event or first tag, for the pill under its headline.
  String? get _tag {
    final a = article;
    final named = a.incidentName?.trim();
    if (named != null && named.isNotEmpty) return named;
    for (final tag in a.tags) {
      if (tag.trim().isNotEmpty) return tag.trim();
    }
    return a.category.isNotEmpty && a.category != 'News' ? a.category : null;
  }

  @override
  Widget build(BuildContext context) {
    final a = article;
    final hasImage =
        a.cardImageUrl != null && a.cardImageUrl!.trim().isNotEmpty;
    final time = newsTimeAgo(a.displayTime);
    final tag = _tag;
    // Three of the app's tones, the same for the same words.
    final tones = [colors.accent, colors.ai, colors.verified];
    final tone = tag == null ? tones[0] : tones[tag.hashCode.abs() % 3];

    return Material(
      color: colors.surface,
      elevation: dark ? 0 : 2,
      shadowColor: colors.accent.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        // The story in the app, not the publisher's web page. A result shows
        // this app's headline and summary, so that is what the tap has to
        // open; the publisher is one tap further on, from the story itself.
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => ArticlePage(article: a))),
        child: Container(
          decoration: dark
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.border),
                )
              : null,
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SourceMark(
                          source: NewsArticleSource(
                            id: a.id,
                            name: a.source,
                            url: a.url,
                          ),
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            a.source,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(colors.ink, 12, w: FontWeight.w700),
                          ),
                        ),
                        if (time.isNotEmpty) ...[
                          Text('  ·  ', style: _sans(colors.inkFaint, 12)),
                          Text(
                            time,
                            maxLines: 1,
                            style: _sans(colors.inkSoft, 12),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      a.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _serif(colors.ink, 15, w: FontWeight.w600, h: 1.3),
                    ),
                    if (tag != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: tone.withValues(alpha: dark ? 0.2 : 0.13),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(tone, 11.5, w: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 128,
                  height: 90,
                  child: hasImage
                      ? LoadingPhoto(
                          url: a.cardImageUrl!,
                          previewUrl: a.thumbnailUrl,
                          fit: BoxFit.cover,
                          memCacheWidth: 400,
                          ground: colors.surface2,
                        )
                      : Container(
                          color: colors.surface2,
                          child: Icon(
                            Icons.article_outlined,
                            size: 24,
                            color: colors.inkFaint,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The art over the start and no-results pages: a news card under a magnifying
/// glass, with a question mark in the glass when nothing was found.
class _SearchHero extends StatelessWidget {
  final AppColorScheme colors;
  final bool found;
  const _SearchHero({required this.colors, required this.found});

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.35,
    child: CustomPaint(
      painter: _HeroPainter(colors: colors, found: found),
    ),
  );
}

class _HeroPainter extends CustomPainter {
  final AppColorScheme colors;
  final bool found;
  const _HeroPainter({required this.colors, required this.found});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final tone = colors.accent;
    final paper = colors.surface;
    final paperEdge = colors.border;
    final block = colors.accentSoft;

    // A soft blob behind everything.
    final blob = Path()
      ..moveTo(w * 0.10, h * 0.62)
      ..cubicTo(w * 0.02, h * 0.28, w * 0.28, h * 0.05, w * 0.5, h * 0.12)
      ..cubicTo(w * 0.78, h * 0.0, w * 0.98, h * 0.3, w * 0.92, h * 0.62)
      ..cubicTo(w * 0.9, h * 0.92, w * 0.5, h * 1.02, w * 0.28, h * 0.92)
      ..cubicTo(w * 0.16, h * 0.86, w * 0.12, h * 0.76, w * 0.10, h * 0.62)
      ..close();
    canvas.drawPath(blob, Paint()..color = tone.withValues(alpha: 0.13));

    // The news card, tilted a little, with another behind it.
    void card(double dx, double dy, double angle, double alpha) {
      canvas.save();
      canvas.translate(w * 0.40 + dx, h * 0.52 + dy);
      canvas.rotate(angle);
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w * 0.5, height: h * 0.52),
        const Radius.circular(14),
      );
      canvas.drawRRect(
        r.shift(const Offset(0, 6)),
        Paint()
          ..color = tone.withValues(alpha: 0.16 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawRRect(r, Paint()..color = paper.withValues(alpha: alpha));
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = paperEdge,
      );
      if (alpha == 1) {
        final left = -w * 0.25 + 14, top = -h * 0.26 + 14;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, top, w * 0.5 - 28, 9),
            const Radius.circular(4),
          ),
          Paint()..color = block,
        );
        final image = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top + 20, w * 0.26, h * 0.26),
          const Radius.circular(8),
        );
        canvas.drawRRect(image, Paint()..color = block);
        // A dome and its steps, standing in for a photograph.
        final c = image.outerRect.center;
        final ink = tone.withValues(alpha: 0.5);
        canvas.drawArc(
          Rect.fromCenter(center: c.translate(0, 2), width: 30, height: 30),
          math.pi,
          math.pi,
          true,
          Paint()..color = ink,
        );
        canvas.drawRect(
          Rect.fromCenter(center: c.translate(0, 14), width: 38, height: 8),
          Paint()..color = ink,
        );
        for (var i = 0; i < 3; i++) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                left,
                top + 20 + h * 0.26 + 10 + i * 12,
                w * 0.4 - i * 20,
                6,
              ),
              const Radius.circular(3),
            ),
            Paint()..color = block,
          );
        }
      }
      canvas.restore();
    }

    card(-w * 0.04, h * 0.02, -0.12, 0.6);
    card(0, 0, -0.07, 1);

    // The magnifying glass.
    final lens = Offset(w * 0.60, h * 0.46);
    final radius = h * 0.25;
    canvas.drawCircle(
      lens,
      radius,
      Paint()..color = colors.surface.withValues(alpha: 0.55),
    );
    final handle = Path()
      ..moveTo(lens.dx + radius * 0.70, lens.dy + radius * 0.70)
      ..lineTo(lens.dx + radius * 1.5, lens.dy + radius * 1.5);
    canvas.drawPath(
      handle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = radius * 0.34
        ..color = tone.withValues(alpha: 0.95),
    );
    canvas.drawCircle(
      lens,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.22
        ..shader = LinearGradient(
          colors: [tone, Color.lerp(tone, colors.surface, 0.25)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromCircle(center: lens, radius: radius)),
    );
    if (found) {
      for (var i = 0; i < 3; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: lens.translate(
                radius * 0.18,
                -radius * 0.38 + i * radius * 0.38,
              ),
              width: radius * (1.0 - i * 0.18),
              height: radius * 0.16,
            ),
            const Radius.circular(4),
          ),
          Paint()..color = tone.withValues(alpha: 0.28),
        );
      }
    } else {
      final text = TextPainter(
        text: TextSpan(
          text: '?',
          style: TextStyle(
            fontSize: radius * 1.35,
            fontWeight: FontWeight.w800,
            color: colors.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, lens - Offset(text.width / 2, text.height / 2));
    }

    // A flash of two strokes above the glass.
    final spark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5
      ..color = tone;
    canvas.drawLine(
      Offset(w * 0.80, h * 0.14),
      Offset(w * 0.785, h * 0.04),
      spark,
    );
    canvas.drawLine(
      Offset(w * 0.86, h * 0.28),
      Offset(w * 0.95, h * 0.22),
      spark,
    );
  }

  @override
  bool shouldRepaint(_HeroPainter old) =>
      old.colors != colors || old.found != found;
}

/// A skyline of Indian landmarks along the foot of the page, drawn in the
/// page's blues and fading into it.
class _Skyline extends StatelessWidget {
  final AppColorScheme colors;
  const _Skyline({required this.colors});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SkylinePainter(colors), size: Size.infinite);
}

class _SkylinePainter extends CustomPainter {
  final AppColorScheme colors;
  const _SkylinePainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final tone = colors.accent;
    Paint fill(double alpha) => Paint()..color = tone.withValues(alpha: alpha);

    // Far hills.
    final far = Path()
      ..moveTo(0, h * 0.62)
      ..quadraticBezierTo(w * 0.22, h * 0.40, w * 0.5, h * 0.58)
      ..quadraticBezierTo(w * 0.78, h * 0.72, w, h * 0.5)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(far, fill(0.13));

    // Qutub Minar, left: a tapering tower in bands with a ledge each.
    final qx = w * 0.12, base = h * 0.86;
    for (var i = 0; i < 5; i++) {
      final top = base - h * (0.18 + i * 0.12);
      final bottom = base - h * (i * 0.12);
      final wBottom = w * (0.05 - i * 0.006), wTop = w * (0.043 - i * 0.006);
      canvas.drawPath(
        Path()
          ..moveTo(qx - wBottom, bottom)
          ..lineTo(qx - wTop, top)
          ..lineTo(qx + wTop, top)
          ..lineTo(qx + wBottom, bottom)
          ..close(),
        fill(0.36),
      );
      canvas.drawRect(
        Rect.fromLTRB(qx - wTop - 3, top - 2, qx + wTop + 3, top + 1),
        fill(0.5),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(qx - w * 0.01, base - h * 0.80, w * 0.02, h * 0.05),
        const Radius.circular(4),
      ),
      fill(0.4),
    );

    // Small domes either side of it.
    void dome(double cx, double baseY, double r, double alpha) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, baseY), width: r * 2, height: r * 2),
        math.pi,
        math.pi,
        true,
        fill(alpha),
      );
      canvas.drawRect(
        Rect.fromLTWH(cx - r * 0.9, baseY, r * 1.8, h * 0.07),
        fill(alpha),
      );
      canvas.drawRect(
        Rect.fromLTWH(cx - 1, baseY - r - h * 0.05, 2, h * 0.05),
        fill(alpha),
      );
    }

    dome(w * 0.24, base - h * 0.16, w * 0.032, 0.3);
    dome(w * 0.05, base - h * 0.1, w * 0.026, 0.26);

    // Parliament, centre: a wide round hall of columns under a low roof.
    final px = w * 0.5, pw = w * 0.34, py = base - h * 0.08;
    canvas.drawRect(
      Rect.fromLTWH(px - pw / 2, py - h * 0.2, pw, h * 0.2),
      fill(0.26),
    );
    canvas.drawRect(
      Rect.fromLTWH(px - pw / 2 - 4, py - h * 0.24, pw + 8, h * 0.04),
      fill(0.34),
    );
    for (var i = 0; i <= 18; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          px - pw / 2 + 6 + i * ((pw - 12) / 18),
          py - h * 0.2,
          2,
          h * 0.2,
        ),
        Paint()..color = colors.surface.withValues(alpha: 0.5),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(px - 1, py - h * 0.38, 2, h * 0.14),
      fill(0.4),
    );
    canvas.drawRect(
      Rect.fromLTWH(px + 1, py - h * 0.38, w * 0.03, h * 0.04),
      fill(0.5),
    );

    // India Gate in front of it: a tall block with an arch.
    final gx = w * 0.45, gw = w * 0.15, gy = base;
    final gate = Path()
      ..addRect(Rect.fromLTWH(gx, gy - h * 0.34, gw, h * 0.34))
      ..addArc(
        Rect.fromCenter(
          center: Offset(gx + gw / 2, gy - h * 0.12),
          width: gw * 0.42,
          height: h * 0.26,
        ),
        math.pi,
        math.pi,
      )
      ..addRect(
        Rect.fromLTWH(gx + gw * 0.29, gy - h * 0.12, gw * 0.42, h * 0.12),
      );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTWH(gx, gy - h * 0.34, gw, h * 0.34)),
        Path()
          ..addArc(
            Rect.fromCenter(
              center: Offset(gx + gw / 2, gy - h * 0.12),
              width: gw * 0.42,
              height: h * 0.26,
            ),
            math.pi,
            math.pi,
          )
          ..addRect(
            Rect.fromLTWH(gx + gw * 0.29, gy - h * 0.12, gw * 0.42, h * 0.12),
          ),
      ),
      fill(0.42),
    );
    canvas.drawRect(
      Rect.fromLTWH(gx - 3, gy - h * 0.37, gw + 6, h * 0.035),
      fill(0.5),
    );
    gate.reset();

    // Rashtrapati Bhavan, right: a dome on a long base.
    final rx = w * 0.80;
    canvas.drawRect(
      Rect.fromLTWH(rx - w * 0.14, base - h * 0.16, w * 0.28, h * 0.16),
      fill(0.28),
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(rx, base - h * 0.16),
        width: w * 0.11,
        height: h * 0.3,
      ),
      math.pi,
      math.pi,
      true,
      fill(0.38),
    );
    canvas.drawRect(
      Rect.fromLTWH(rx - 1, base - h * 0.45, 2, h * 0.08),
      fill(0.45),
    );
    for (final dx in [-0.12, 0.12]) {
      dome(rx + w * dx, base - h * 0.16, w * 0.018, 0.3);
    }

    // Birds over the tower.
    final bird = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = tone.withValues(alpha: 0.5);
    for (final (bx, by, s) in [(0.2, 0.18, 9.0), (0.27, 0.08, 7.0)]) {
      final c = Offset(w * bx, h * by);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - s, c.dy)
          ..quadraticBezierTo(c.dx - s / 2, c.dy - s / 2, c.dx, c.dy + 1)
          ..quadraticBezierTo(c.dx + s / 2, c.dy - s / 2, c.dx + s, c.dy),
        bird,
      );
    }

    // Trees and the near hill.
    void tree(double cx, double r) {
      canvas.drawRect(Rect.fromLTWH(cx - 2, base - r * 0.5, 4, r), fill(0.32));
      canvas.drawCircle(Offset(cx, base - r * 1.2), r, fill(0.3));
      canvas.drawCircle(
        Offset(cx - r * 0.6, base - r * 0.8),
        r * 0.7,
        fill(0.26),
      );
      canvas.drawCircle(
        Offset(cx + r * 0.6, base - r * 0.8),
        r * 0.7,
        fill(0.26),
      );
    }

    tree(w * 0.02, 22);
    tree(w * 0.97, 26);
    tree(w * 0.92, 16);
    final near = Path()
      ..moveTo(0, h * 0.92)
      ..quadraticBezierTo(w * 0.3, h * 0.80, w * 0.6, h * 0.90)
      ..quadraticBezierTo(w * 0.85, h * 0.96, w, h * 0.86)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(near, fill(0.18));
  }

  @override
  bool shouldRepaint(_SkylinePainter old) => old.colors != colors;
}
