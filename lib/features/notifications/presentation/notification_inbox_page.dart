import '../../../core/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/english_date.dart';
import '../../../core/notifications/push_notifications.dart';
import '../../../core/storage/onboarding_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../news/domain/entities/news_article.dart';
import '../data/inbox_category.dart';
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

/// What the chips above the list narrow it to: everything, one kind of alert,
/// or one subject.
class _Filter {
  final String label;
  final IconData? icon;
  final bool Function(InboxItem) test;

  const _Filter(this.label, this.icon, this.test);
}

bool _any(InboxItem _) => true;

/// A narrowed list is topped up with older alerts until it has this many, enough
/// to fill a screen.
const _fill = 8;

/// The most pages one top-up asks for; scrolling on asks for more.
const _fillPages = 6;

const Map<InboxCategory, (String, IconData)> _subjects = {
  InboxCategory.elections: ('Elections', Icons.how_to_vote_outlined),
  InboxCategory.politics: ('Politics', Icons.groups_outlined),
  InboxCategory.parliament: ('Parliament', Icons.account_balance_outlined),
  InboxCategory.policy: ('Policy', Icons.policy_outlined),
  InboxCategory.courts: ('Courts', Icons.gavel_outlined),
  InboxCategory.economy: ('Economy', Icons.trending_up_rounded),
  InboxCategory.world: ('World', Icons.public_rounded),
  InboxCategory.defence: ('Defence', Icons.shield_outlined),
  InboxCategory.sports: ('Sports', Icons.sports_cricket_outlined),
  InboxCategory.technology: ('Technology', Icons.memory_rounded),
};

class _NotificationInboxPageState extends State<NotificationInboxPage> {
  final _scroll = ScrollController();
  List<InboxItem>? _items;
  String? _next;
  bool _failed = false;
  bool _loadingMore = false;
  bool _moreFailed = false;
  bool _noTopics = false;

  /// The chip chosen, by its label; null shows everything.
  String? _selected;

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
        _moreFailed = false;
      });
      if (page.items.isNotEmpty) {
        await NotificationInbox.markSeen(page.items.first.id);
      }
      await _topUp();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = _items == null);
    }
  }

  void _maybeLoadMore() {
    if (_loadingMore || _moreFailed || _next == null || !_scroll.hasClients) {
      return;
    }
    if (_scroll.position.extentAfter > 600) return;
    _loadMore();
  }

  /// The next page of older alerts; false if there was none to be had.
  Future<bool> _loadMore() async {
    if (_loadingMore || _next == null) return false;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    try {
      final page = await _load(before: _next);
      if (!mounted) return false;
      final seen = {for (final i in _items!) i.id};
      setState(() {
        _items = [..._items!, ...page.items.where((i) => seen.add(i.id))];
        _next = page.nextCursor;
        _loadingMore = false;
      });
      return true;
    } catch (_) {
      // The place is kept, for "Show older" to try again from.
      if (mounted) {
        setState(() {
          _loadingMore = false;
          _moreFailed = true;
        });
      }
      return false;
    }
  }

  /// Older alerts for a narrowed list too short to scroll.
  Future<void> _topUp() async {
    for (var pages = 0; pages < _fillPages; pages++) {
      if (!mounted || _selected == null || _shown.length >= _fill) return;
      if (!await _loadMore()) return;
    }
  }

  void _select(String? label) {
    setState(() => _selected = label);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _topUp();
  }

  List<_Filter> get _filters {
    final kinds = {for (final i in _items ?? const <InboxItem>[]) i.kind};
    return [
      _Filter('All', null, _any),
      _Filter(
        'Top Stories',
        Icons.star_outline_rounded,
        (i) => i.kind == InboxKind.top,
      ),
      for (final e in _subjects.entries)
        _Filter(
          e.value.$1,
          e.value.$2,
          (i) => inboxCategories(i).contains(e.key),
        ),
      if (kinds.contains(InboxKind.story))
        _Filter(
          'Following',
          Icons.timeline_rounded,
          (i) => i.kind == InboxKind.story,
        ),
      if (kinds.contains(InboxKind.summary))
        _Filter(
          'Summaries',
          Icons.summarize_outlined,
          (i) => i.kind == InboxKind.summary,
        ),
    ];
  }

  List<InboxItem> get _shown {
    final items = _items ?? const <InboxItem>[];
    final filter = _filters.where((f) => f.label == _selected).firstOrNull;
    return filter == null ? items : items.where(filter.test).toList();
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
        // The bar is see-through, so say which way the status bar reads.
        systemOverlayStyle: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        leading: Center(child: AppBackButton()),
        centerTitle: true,
        title: Text(
          tr('Notifications'),
          overflow: TextOverflow.ellipsis,
          style: AppTypography.headline(colors.ink, size: 21),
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
    if (items == null) return const Center(child: _Spinner(22));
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

    final shown = _shown;
    final rows = <Widget>[];
    String? lastGroup;
    for (final item in shown) {
      final group = _groupOf(item.sentAt);
      if (group != lastGroup) {
        rows.add(_GroupHeader(label: group, colors: colors));
        lastGroup = group;
      }
      rows.add(
        _InboxRow(
          key: ValueKey(item.id),
          item: item,
          colors: colors,
          unseen: item.id > _seenAtOpen,
          // The newest alert is picked out.
          lead: identical(item, shown.first),
          onTap: () => _open(item),
        ),
      );
    }
    if (_loadingMore) {
      rows.add(
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: _Spinner(18)),
        ),
      );
    } else if (_next != null && (shown.length < _fill || _moreFailed)) {
      rows.add(
        Padding(
          padding: const EdgeInsets.all(8),
          child: Center(
            child: TextButton(
              onPressed: () => _loadMore().then((_) => _topUp()),
              child: Text(tr('Show older')),
            ),
          ),
        ),
      );
    } else if (shown.isEmpty) {
      rows.add(
        SizedBox(
          height: 300,
          child: _Message(
            colors: colors,
            icon: Icons.notifications_none,
            text: tr('No notifications in the last 30 days.'),
          ),
        ),
      );
    }

    return Column(
      children: [
        _Filters(
          filters: _filters,
          selected: _selected,
          colors: colors,
          onSelected: _select,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: rows.length,
              itemBuilder: (_, i) => rows[i],
            ),
          ),
        ),
      ],
    );
  }

  static String _groupOf(DateTime sentAt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(sentAt.year, sentAt.month, sentAt.day);
    final days = today.difference(day).inDays;
    if (days <= 0) return tr('Today');
    if (days == 1) return tr('Yesterday');
    // Scrolling back covers a month, so older days are told apart.
    return englishDate('EEE d MMM').format(sentAt);
  }
}

class _Spinner extends StatelessWidget {
  final double size;
  const _Spinner(this.size);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: const CircularProgressIndicator(strokeWidth: 2),
  );
}

/// The row of chips, which stays put while the list scrolls under it.
class _Filters extends StatelessWidget {
  final List<_Filter> filters;
  final String? selected;
  final AppColorScheme colors;
  final ValueChanged<String?> onSelected;

  const _Filters({
    required this.filters,
    required this.selected,
    required this.colors,
    required this.onSelected,
  });

  Widget _chip(_Filter filter) {
    final all = filter.test == _any;
    final on = all ? selected == null : selected == filter.label;
    final ink = on ? colors.onAccent : colors.ink;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: on ? colors.accent : colors.surface.withValues(alpha: 0.6),
        shape: StadiumBorder(
          side: BorderSide(
            color: on ? colors.accent : colors.inkFaint.withValues(alpha: 0.45),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('inbox-filter-${filter.label}'),
          onTap: () => onSelected(all ? null : filter.label),
          child: Padding(
            padding: EdgeInsets.fromLTRB(all ? 16 : 10, 8, all ? 16 : 12, 8),
            child: Row(
              children: [
                if (filter.icon != null) ...[
                  Icon(filter.icon, size: 17, color: ink),
                  const SizedBox(width: 6),
                ],
                Text(
                  tr(filter.label),
                  style: AppTypography.bodyMed(ink, size: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 4),
    child: Row(children: [for (final f in filters) _chip(f)]),
  );
}

class _GroupHeader extends StatelessWidget {
  final String label;
  final AppColorScheme colors;
  const _GroupHeader({required this.label, required this.colors});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
    child: Row(
      children: [
        Text(label, style: AppTypography.headline(colors.ink, size: 16)),
        const SizedBox(width: 14),
        Expanded(child: Divider(height: 1, color: colors.border)),
      ],
    ),
  );
}

/// The lead card's photograph ends on a slant.
class _Slant extends CustomClipper<Path> {
  const _Slant();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width - 18, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_Slant oldClipper) => false;
}

class _InboxRow extends StatelessWidget {
  final InboxItem item;
  final AppColorScheme colors;
  final bool unseen;
  final bool lead;
  final VoidCallback onTap;

  const _InboxRow({
    super.key,
    required this.item,
    required this.colors,
    required this.unseen,
    required this.lead,
    required this.onTap,
  });

  /// What the alert was for.
  (String, IconData) get _kind => switch (item.kind) {
    InboxKind.top => (tr('Top story'), Icons.star_rounded),
    InboxKind.story => (
      item.storyName?.trim().isNotEmpty == true
          ? '${tr('Story update')} · ${item.storyName!.trim()}'
          : tr('Story update'),
      Icons.timeline_rounded,
    ),
    InboxKind.summary => (
      item.summaryPeriod == 'week' ? tr('Weekly summary') : tr('Daily summary'),
      Icons.summarize_rounded,
    ),
  };

  Widget _picture(BuildContext context, double width, double height) {
    final image = item.article?.cardImageUrl?.trim() ?? '';
    if (image.isEmpty) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.accent, const Color(0xFF0B3A55)],
          ),
        ),
        child: Icon(
          item.kind == InboxKind.summary
              ? Icons.auto_awesome_rounded
              : Icons.article_outlined,
          size: 30,
          color: Colors.white,
        ),
      );
    }
    return SizedBox(
      width: width,
      height: height,
      child: LoadingPhoto(
        url: image,
        previewUrl: item.article?.thumbnailUrl,
        fit: BoxFit.cover,
        // Faces sit towards the top of a press photo.
        alignment: const Alignment(0, -0.4),
        // A wide photograph is cropped to this box, so decode past its width.
        memCacheWidth: (width * 1.6 * MediaQuery.devicePixelRatioOf(context))
            .round(),
        ground: colors.surface2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (label, icon) = _kind;
    // Taller where the reader has asked for larger text, and for the scripts
    // whose letters reach further up and down than English ones.
    final tall = OnboardingStorage.languageCode == 'en' ? 0 : 12;
    final height = MediaQuery.textScalerOf(
      context,
    ).scale((lead ? 106.0 : 96.0) + tall);
    final width = MediaQuery.sizeOf(context).width < 360 ? 88.0 : 106.0;
    final radius = BorderRadius.circular(16);
    final dark = Theme.of(context).brightness == Brightness.dark;

    final picture = lead
        ? ClipPath(
            clipper: const _Slant(),
            child: _picture(context, width + 12, height),
          )
        : ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _picture(context, width, height - 8),
          );

    final card = Material(
      color: lead || unseen
          ? Color.alphaBlend(
              colors.accent.withValues(alpha: lead ? 0.14 : 0.07),
              colors.surface,
            )
          : colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: lead
              ? colors.accent
              : unseen
              ? colors.accent.withValues(alpha: 0.45)
              : colors.border,
          width: lead ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Row(
            children: [
              Padding(
                padding: EdgeInsets.only(left: lead ? 0 : 4),
                child: picture,
              ),
              SizedBox(width: lead ? 4 : 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 14, color: colors.accent),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyMed(
                              colors.accent,
                              size: 11.5,
                            ),
                          ),
                        ),
                        if (unseen) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: const ValueKey('inbox-unseen-dot'),
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Flexible(
                      child: Text(
                        item.kind == InboxKind.summary
                            ? _summaryTitle
                            : item.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMed(
                          colors.ink,
                          size: lead ? 14 : 13,
                        ).copyWith(height: 1.25),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: colors.inkFaint,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            newsTimeAgo(item.sentAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body(
                              colors.inkFaint,
                              size: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            if (lead)
              BoxShadow(
                color: colors.accent.withValues(alpha: dark ? 0.35 : 0.2),
                blurRadius: 14,
              )
            else if (!dark)
              const BoxShadow(
                color: Color(0x12073A55),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
          ],
        ),
        child: card,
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
