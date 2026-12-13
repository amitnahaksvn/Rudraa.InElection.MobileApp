import 'dart:async';
import 'package:flutter/material.dart';
import 'civic_widgets.dart';
import '../theme/app_typography.dart';
import '../localization/app_localizations.dart';

typedef CivicLoader<T> =
    Future<List<T>> Function(
      String query,
      String filter,
      int offset,
      int limit,
    );

/// Search, filters and pagination share one request generation so old network
/// responses cannot overwrite a newer search or append to a different filter.
class CivicDirectory<T> extends StatefulWidget {
  final String title, subtitle, searchHint, emptyMessage;
  final Map<String, String> filters;
  final CivicLoader<T> load;
  final Widget Function(BuildContext, T, int) itemBuilder;
  final Widget? introduction;
  final Widget? searchScope;
  final Object? requestKey;
  const CivicDirectory({
    super.key,
    required this.title,
    required this.subtitle,
    required this.searchHint,
    required this.emptyMessage,
    required this.load,
    required this.itemBuilder,
    this.filters = const {'all': 'All'},
    this.introduction,
    this.searchScope,
    this.requestKey,
  });
  @override
  State<CivicDirectory<T>> createState() => _CivicDirectoryState<T>();
}

class _CivicDirectoryState<T> extends State<CivicDirectory<T>> {
  static const _pageSize = 40;
  final _search = TextEditingController();
  Timer? _debounce;
  List<T> _items = [];
  String _filter = 'all';
  int _generation = 0;
  bool _loading = true, _more = true, _loadingMore = false;
  Object? _error;
  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(covariant CivicDirectory<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.requestKey != widget.requestKey) {
      _debounce?.cancel();
      _fetch();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool append = false}) async {
    final generation = ++_generation;
    setState(() {
      _error = null;
      if (append) {
        _loadingMore = true;
      } else {
        _loading = true;
        _loadingMore = false;
        _items = [];
      }
    });
    try {
      final page = await widget.load(
        _search.text.trim(),
        _filter,
        append ? _items.length : 0,
        _pageSize,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = append ? [..._items, ...page] : page;
        _more = page.length == _pageSize;
      });
    } catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    _debounce = Timer(const Duration(milliseconds: 300), _fetch);
  }

  void _filterChanged(String filter) {
    _debounce?.cancel();
    setState(() => _filter = filter);
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: Column(
              children: [
                CivicHeader(
                  title: tr(widget.title),
                  subtitle: tr(widget.subtitle),
                ),
                if (widget.searchScope != null) widget.searchScope!,
                CivicSearch(
                  hint: tr(widget.searchHint),
                  controller: _search,
                  onChanged: _searchChanged,
                  onSubmitted: (_) {
                    _debounce?.cancel();
                    _fetch();
                  },
                ),
                if (widget.filters.length > 1)
                  CivicFilters(
                    options: widget.filters.map((k, v) => MapEntry(k, tr(v))),
                    selected: _filter,
                    onSelected: _filterChanged,
                  ),
                const SizedBox(height: 8),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _error != null && _items.isEmpty
                      ? CivicMessage(
                          title: tr('Could not load records'),
                          message: tr('Check your connection and try again.'),
                          onRetry: _fetch,
                        )
                      : _items.isEmpty
                      ? CivicMessage(
                          title: tr('No matching records'),
                          message: tr(widget.emptyMessage),
                        )
                      : RefreshIndicator(
                          onRefresh: _fetch,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                            children: [
                              if (widget.introduction != null) ...[
                                widget.introduction!,
                                const SizedBox(height: 8),
                              ],
                              Text(
                                trf('{n} records shown', {
                                      'n': '${_items.length}',
                                    }) +
                                    (_more ? tr(' • more available') : ''),
                                style: AppTypography.caption(c.inkSoft),
                              ),
                              const SizedBox(height: 12),
                              for (var i = 0; i < _items.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: widget.itemBuilder(
                                    context,
                                    _items[i],
                                    i,
                                  ),
                                ),
                              if (_error != null)
                                Padding(
                                  padding: EdgeInsets.all(12),
                                  child: Text(
                                    tr(
                                      'Could not load more records. Please try again.',
                                    ),
                                  ),
                                ),
                              if (_more)
                                OutlinedButton(
                                  onPressed: _loadingMore
                                      ? null
                                      : () => _fetch(append: true),
                                  child: Text(
                                    _loadingMore
                                        ? tr('Loading…')
                                        : _error != null
                                        ? tr('Try again')
                                        : tr('Load more'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
