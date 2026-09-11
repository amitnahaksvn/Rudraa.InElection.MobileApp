import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/repositories/news_repository.dart';
import '../../domain/entities/news_article.dart';
import '../pages/news_detail_page.dart';

Future<void> showStoryTimeline(BuildContext context, NewsArticle article) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF101D1E),
      showDragHandle: true,
      builder: (_) => _StoryTimeline(article: article),
    );

class _StoryTimeline extends StatefulWidget {
  final NewsArticle article;
  const _StoryTimeline({required this.article});
  @override
  State<_StoryTimeline> createState() => _StoryTimelineState();
}

class _StoryTimelineState extends State<_StoryTimeline> {
  final _repository = NewsRepository();
  final List<NewsArticle> _items = [];
  String? _cursor;
  bool _loading = true;
  bool _failed = false;
  bool _loaded = false;
  String _description = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await _repository.getTimeline(
        widget.article.incidentId!,
        after: _cursor,
      );
      if (!mounted) return;
      setState(() {
        final seen = _items.map((a) => a.id).toSet();
        _items.addAll(data.items.where((a) => seen.add(a.id)));
        _cursor = data.nextCursor;
        _description = data.description;
        _loaded = true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.78,
    child: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Story so far',
                  style: GoogleFonts.lora(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close timeline',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white70),
              ),
            ],
          ),
          Text(
            widget.article.incidentName ?? 'The story behind this article',
            style: const TextStyle(
              color: Color(0xFF60E5D9),
              fontSize: 16,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _description.isEmpty
                ? 'From the first report to the developments that followed.'
                : _description,
            style: const TextStyle(color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 24),
          for (final article in _items)
            _TimelineEntry(
              article: article,
              current: article.id == widget.article.id,
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF60E5D9)),
              ),
            ),
          if (_failed) ...[
            const Text(
              'The timeline couldn’t load. Please try again.',
              style: TextStyle(color: Colors.white70),
            ),
            TextButton(onPressed: _load, child: const Text('Retry')),
          ] else if (!_loading && _cursor != null)
            OutlinedButton(
              onPressed: _load,
              child: const Text('More developments'),
            ),
          if (_loaded && _items.isEmpty)
            const Text(
              'No linked reports are available yet.',
              style: TextStyle(color: Colors.white70),
            ),
        ],
      ),
    ),
  );
}

class _TimelineEntry extends StatelessWidget {
  final NewsArticle article;
  final bool current;
  const _TimelineEntry({required this.article, required this.current});
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The time sits on the rail rather than under the headline: read down
        // the left edge and the chronology is the first thing you get.
        SizedBox(
          width: 56,
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Text(
              newsTimeAgo(article.displayTime),
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 24,
          child: Column(
            children: [
              Icon(
                current ? Icons.radio_button_checked : Icons.circle_outlined,
                size: 18,
                color: const Color(0xFF60E5D9),
              ),
              const Expanded(
                child: VerticalDivider(color: Color(0xFF2D5350), width: 1),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NewsDetailPage(article: article),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    article.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(
                      text: article.source,
                      children: current
                          ? const [
                              TextSpan(
                                text: ' · You’re here',
                                style: TextStyle(color: Color(0xFF60E5D9)),
                              ),
                            ]
                          : null,
                    ),
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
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
