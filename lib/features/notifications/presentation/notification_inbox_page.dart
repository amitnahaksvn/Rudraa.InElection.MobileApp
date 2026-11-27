import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/english_date.dart';
import '../../../core/notifications/push_notifications.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../news/domain/entities/news_article.dart';
import '../data/notification_inbox.dart';

/// The alerts this reader was sent in the last 30 days, newest first, so one
/// missed on the lock screen can still be opened. A row opens exactly what the
/// alert opened (the story as the feed's first card, or the summary).
class NotificationInboxPage extends StatefulWidget {
  /// Loads a page; the API by default, a fake in tests.
  final Future<InboxPage> Function({String? before})? load;

  /// Opens a row's link; the alert-tap path by default.
  final void Function(Uri link)? open;

  const NotificationInboxPage({super.key, this.load, this.open});

  static Future<void> push(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const NotificationInboxPage()));

  @override
  State<NotificationInboxPage> createState() => _NotificationInboxPageState();
}

class _NotificationInboxPageState extends State<NotificationInboxPage> {
  final _scroll = ScrollController();
  List<InboxItem>? _items;
  String? _next;
  bool _failed = false;
  bool _loadingMore = false;
  bool _noTopics = false;

  /// Rows newer than this were unseen when the page opened, and keep their dot.
  int _seenAtOpen = 1 << 62;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    _start();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<InboxPage> _load({String? before}) =>
      (widget.load ??
      ({String? before}) =>
          NotificationInbox.page(before: before))(before: before);

  Future<void> _start() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _seenAtOpen = prefs.getInt('notification_inbox_seen_id') ?? 0;
    } catch (_) {}
    if (widget.load == null) {
      final topics = await NotificationInbox.topics();
      if (topics.isEmpty) {
        if (mounted) setState(() => _noTopics = true);
        return;
      }
    }
    await _reload();
  }

  Future<void> _reload() async {
    try {
      final page = await _load();
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _next = page.nextCursor;
        _failed = false;
      });
      if (page.items.isNotEmpty) {
        await NotificationInbox.markSeen(page.items.first.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = _items == null);
    }
  }

  void _maybeLoadMore() {
    if (_loadingMore || _next == null || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter > 600) return;
    _loadMore();
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final page = await _load(before: _next);
      if (!mounted) return;
      final seen = {for (final i in _items!) i.id};
      setState(() {
        _items = [..._items!, ...page.items.where((i) => seen.add(i.id))];
        _next = page.nextCursor;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _next = null;
          _loadingMore = false;
        });
      }
    }
  }

  void _open(InboxItem item) {
    final link = item.link;
    if (link == null) return;
    (widget.open ?? PushNotifications.open)(link);
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    return Scaffold(
      backgroundColor: colors.page,
      appBar: AppBar(
        backgroundColor: colors.page,
        surfaceTintColor: colors.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          color: colors.ink,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        titleSpacing: 0,
        title: Text(
          tr('Notifications'),
          style: AppTypography.bodyMed(colors.ink, size: 17),
        ),
      ),
      body: _body(colors),
    );
  }

  Widget _body(AppColorScheme colors) {
    if (_noTopics) {
      return _Message(
        colors: colors,
        icon: Icons.notifications_off_outlined,
        text: tr(
          'Turn on alerts in You > Settings, or follow a story, and the alerts you get will be kept here.',
        ),
      );
    }
    if (_failed) {
      return _Message(
        colors: colors,
        icon: Icons.cloud_off_outlined,
        text: tr('Could not load your notifications.'),
        action: TextButton(
          onPressed: () {
            setState(() => _failed = false);
            _reload();
          },
          child: Text(tr('Try again')),
        ),
      );
    }
    final items = _items;
    if (items == null) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: 360,
              child: _Message(
                colors: colors,
                icon: Icons.notifications_none,
                text: tr('No notifications in the last 30 days.'),
              ),
            ),
          ],
        ),
      );
    }

    final rows = <Widget>[];
    String? lastGroup;
    for (final item in items) {
      final group = _groupOf(item.sentAt);
      if (group != lastGroup) {
        rows.add(_GroupHeader(label: group, colors: colors));
        lastGroup = group;
      }
      rows.add(
        _InboxRow(
          item: item,
          colors: colors,
          unseen: item.id > _seenAtOpen,
          onTap: () => _open(item),
        ),
      );
    }
    if (_loadingMore) {
      rows.add(
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: rows,
      ),
    );
  }

  static String _groupOf(DateTime sentAt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(sentAt.year, sentAt.month, sentAt.day);
    final days = today.difference(day).inDays;
    if (days <= 0) return tr('Today');
    if (days == 1) return tr('Yesterday');
    return tr('Earlier');
  }
}

class _GroupHeader extends StatelessWidget {
  final String label;
  final AppColorScheme colors;
  const _GroupHeader({required this.label, required this.colors});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
    child: Text(
      label.toUpperCase(),
      style: AppTypography.mono(colors.inkFaint, size: 11),
    ),
  );
}

class _InboxRow extends StatelessWidget {
  final InboxItem item;
  final AppColorScheme colors;
  final bool unseen;
  final VoidCallback onTap;

  const _InboxRow({
    required this.item,
    required this.colors,
    required this.unseen,
    required this.onTap,
  });

  String get _label => switch (item.kind) {
    InboxKind.top => tr('Top story'),
    InboxKind.story =>
      item.storyName?.trim().isNotEmpty == true
          ? '${tr('Story update')} · ${item.storyName!.trim()}'
          : tr('Story update'),
    InboxKind.summary =>
      item.summaryPeriod == 'week' ? tr('Weekly summary') : tr('Daily summary'),
  };

  @override
  Widget build(BuildContext context) {
    final image = item.article?.cardImageUrl;
    final isSummary = item.kind == InboxKind.summary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 64,
                height: 64,
                child: image != null && image.trim().isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: image,
                        fit: BoxFit.cover,
                        memCacheWidth: 200,
                        placeholder: (_, _) =>
                            Container(color: colors.surface2),
                        errorWidget: (_, _, _) =>
                            Container(color: colors.surface2),
                      )
                    : Container(
                        color: colors.surface2,
                        child: Icon(
                          isSummary
                              ? Icons.summarize_outlined
                              : Icons.article_outlined,
                          size: 22,
                          color: colors.accent,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      item.kind == InboxKind.top
                          ? colors.accent
                          : colors.inkFaint,
                      size: 10.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isSummary ? _summaryTitle : item.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMed(
                      colors.ink,
                      size: 14.5,
                    ).copyWith(height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    newsTimeAgo(item.sentAt),
                    style: AppTypography.mono(colors.inkFaint, size: 10),
                  ),
                ],
              ),
            ),
            if (unseen)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 6),
                child: Container(
                  key: const ValueKey('inbox-unseen-dot'),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// "Daily summary · Thu 26 Nov" comes from the server in English; the
  /// period is already the row's label, so the title is just its date (in
  /// English, as the summary pages date themselves).
  String get _summaryTitle {
    final date = DateTime.tryParse(item.summaryKey ?? '');
    if (date == null) return item.title;
    final label = englishDate('EEE d MMM').format(date);
    return item.summaryPeriod == 'week' ? '${tr('Week ending')} $label' : label;
  }
}

class _Message extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String text;
  final Widget? action;

  const _Message({
    required this.colors,
    required this.icon,
    required this.text,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: colors.inkFaint),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTypography.body(
              colors.inkFaint,
              size: 13.5,
            ).copyWith(height: 1.5),
          ),
          ?action,
        ],
      ),
    ),
  );
}
