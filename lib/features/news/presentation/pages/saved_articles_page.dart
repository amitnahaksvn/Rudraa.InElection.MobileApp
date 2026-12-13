import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import '../../../../core/navigation/app_shell.dart';
import '../../../auth/presentation/pages/phone_page.dart';
import '../../../reels/presentation/bloc/reel_event.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../article_actions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/loading_photo.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../data/repositories/news_interaction_repository.dart';
import '../../domain/entities/news_article.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../data/repositories/news_repository.dart';
import 'saved_story_pager_page.dart';
import '../../../../core/localization/app_localizations.dart';

/// Which of the user's three lists to show.
enum ArticleListKind { saved, liked, disliked }

/// The user's saved, liked or disliked articles, reached from the You tab.
///
/// Reads the lists from the API rather than from feed state, so they include
/// items saved on another device or in an earlier session — and items whose
/// story has since aged out of the live feed entirely.
class SavedArticlesPage extends StatefulWidget {
  final ArticleListKind kind;
  final NewsInteractionRepository? repository;
  final WidgetBuilder? signInBuilder;

  /// Supplied only by tests; opened stories otherwise talk to the live feed.
  final NewsRepository? newsRepository;

  const SavedArticlesPage({
    super.key,
    required this.kind,
    this.repository,
    this.signInBuilder,
    this.newsRepository,
  });

  @override
  State<SavedArticlesPage> createState() => _SavedArticlesPageState();
}

class _SavedArticlesPageState extends State<SavedArticlesPage> {
  late final NewsInteractionRepository _repo;
  late Future<List<NewsArticle>> _future;

  @override
  void initState() {
    super.initState();
    _repo =
        widget.repository ??
        NewsInteractionRepository(
          const ApiClient(timeout: Duration(seconds: 30)),
        );
    _future = _load();
  }

  Future<List<NewsArticle>> _load() => !TokenStorage.isAuthenticated
      ? Future.value([])
      : switch (widget.kind) {
          ArticleListKind.saved => _repo.getSaved(),
          ArticleListKind.liked => _repo.getLiked(),
          ArticleListKind.disliked => _repo.getDisliked(),
        };

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    // The FutureBuilder owns the error UI; a failed pull-to-refresh must not
    // also escape as an unhandled asynchronous exception.
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> _signIn() async {
    final signedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: widget.signInBuilder ?? (_) => const PhonePage(),
      ),
    );
    if (!mounted || signedIn != true) return;
    context.read<ReelBloc>().add(const ReelInteractionsRequested());
    await _refresh();
  }

  String get _heading => switch (widget.kind) {
    ArticleListKind.saved => tr('Saved'),
    ArticleListKind.liked => tr('Liked'),
    ArticleListKind.disliked => tr('Disliked'),
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      builder: (context, state) {
        final colors = civicColors(context);
        final kind = widget.kind;

        return Scaffold(
          backgroundColor: colors.page,
          body: SafeArea(
            bottom: false,
            child: FutureBuilder<List<NewsArticle>>(
              future: _future,
              builder: (context, snap) {
                final loading = snap.connectionState == ConnectionState.waiting;
                final items = snap.data ?? const <NewsArticle>[];
                final showList =
                    !loading &&
                    TokenStorage.isAuthenticated &&
                    !snap.hasError &&
                    items.isNotEmpty;

                Widget body;
                if (loading) {
                  body = SliverList.separated(
                    itemCount: 4,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, _) => _SkeletonTile(colors: colors),
                  );
                } else if (!TokenStorage.isAuthenticated) {
                  body = _messageSliver(
                    _Message(
                      colors: colors,
                      icon: Icons.lock_outline_rounded,
                      title: TokenStorage.sessionExpired
                          ? tr('Session expired')
                          : tr('Sign in to see your list'),
                      body: TokenStorage.sessionExpired
                          ? tr(
                              'Sign in again to access your saved, liked and disliked articles.',
                            )
                          : tr(
                              'Your saved, liked and disliked articles stay with your account, on every device.',
                            ),
                      actionLabel: tr('Sign in'),
                      onAction: _signIn,
                    ),
                  );
                } else if (snap.hasError) {
                  final expired =
                      snap.error is ApiException &&
                      (snap.error as ApiException).statusCode == 401;
                  body = _messageSliver(
                    _Message(
                      colors: colors,
                      icon: Icons.cloud_off_rounded,
                      title: "Couldn't load your list",
                      // An expired session is by far the likeliest cause
                      // here, and it isn't obvious from a generic network
                      // message.
                      body: expired
                          ? tr(
                              'Your session has expired. Sign in again to see your list.',
                            )
                          : tr('Check your connection and try again.'),
                      actionLabel: expired ? tr('Sign in') : tr('Retry'),
                      onAction: expired ? _signIn : _refresh,
                    ),
                  );
                } else if (items.isEmpty) {
                  body = _messageSliver(
                    _Message(
                      colors: colors,
                      icon: _outlineIcon(kind),
                      title: switch (kind) {
                        ArticleListKind.saved => tr('Nothing saved yet'),
                        ArticleListKind.liked => tr('Nothing liked yet'),
                        ArticleListKind.disliked => tr('Nothing disliked yet'),
                      },
                      body: switch (kind) {
                        ArticleListKind.saved => tr(
                          'Tap the bookmark on any story and it will wait for you here.',
                        ),
                        ArticleListKind.liked => tr(
                          'Tap the thumbs-up on any story and it will show up here.',
                        ),
                        ArticleListKind.disliked => tr(
                          'Tap the thumbs-down on any story and it will show up here.',
                        ),
                      },
                      actionLabel: tr('Browse stories'),
                      onAction: () => Navigator.of(context).maybePop(),
                    ),
                  );
                } else {
                  final sections = _sections(items);
                  // The stories in the order the list shows them, so a swipe
                  // in the reader moves to the row below.
                  final ordered = [
                    for (final section in sections) ...section.items,
                  ];
                  body = SliverList.list(
                    children: [
                      for (final section in sections) ...[
                        _SectionLabel(label: section.label, colors: colors),
                        for (final a in section.items) ...[
                          _StoryTile(
                            article: a,
                            colors: colors,
                            kind: kind,
                            active: switch (kind) {
                              ArticleListKind.saved => state.isSaved(a.id),
                              ArticleListKind.liked => state.isLiked(a.id),
                              ArticleListKind.disliked => state.isDisliked(
                                a.id,
                              ),
                            },
                            onToggle: () => interactWithArticle(
                              context,
                              a,
                              save: kind == ArticleListKind.saved,
                              dislike: kind == ArticleListKind.disliked,
                            ),
                            onOpen: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SavedStoryPagerPage(
                                  articles: ordered,
                                  initialIndex: ordered.indexOf(a),
                                  repository: widget.newsRepository,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ],
                  );
                }

                return RefreshIndicator(
                  onRefresh: _refresh,
                  color: colors.accent,
                  backgroundColor: colors.surface,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: _Header(
                          colors: colors,
                          heading: _heading,
                          icon: _filledIcon(kind),
                          count: showList ? items.length : null,
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        sliver: body,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _messageSliver(Widget child) =>
      SliverFillRemaining(hasScrollBody: false, child: child);

  /// Newest first, grouped the way people remember when they read something.
  List<({String label, List<NewsArticle> items})> _sections(
    List<NewsArticle> items,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final order = [tr('Today'), tr('This week'), tr('Earlier')];
    final groups = {for (final l in order) l: <NewsArticle>[]};
    for (final a in items) {
      final t = a.displayTime?.toLocal();
      final label = t == null
          ? tr('Earlier')
          : !t.isBefore(today)
          ? tr('Today')
          : today.difference(DateTime(t.year, t.month, t.day)).inDays < 7
          ? tr('This week')
          : tr('Earlier');
      groups[label]!.add(a);
    }
    return [
      for (final l in order)
        if (groups[l]!.isNotEmpty) (label: l, items: groups[l]!),
    ];
  }
}

/// The list's icon while the story is on it.
IconData _filledIcon(ArticleListKind kind) => switch (kind) {
  ArticleListKind.saved => Icons.bookmark_rounded,
  ArticleListKind.liked => Icons.thumb_up_rounded,
  ArticleListKind.disliked => Icons.thumb_down_rounded,
};

/// The list's icon once the story has been taken off it.
IconData _outlineIcon(ArticleListKind kind) => switch (kind) {
  ArticleListKind.saved => Icons.bookmark_border_rounded,
  ArticleListKind.liked => Icons.thumb_up_off_alt_rounded,
  ArticleListKind.disliked => Icons.thumb_down_off_alt_rounded,
};

/// The page's own title: a large serif heading with a count beneath.
class _Header extends StatelessWidget {
  final AppColorScheme colors;
  final String heading;
  final IconData icon;
  final int? count;

  const _Header({
    required this.colors,
    required this.heading,
    required this.icon,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                // The Saved tab has the bottom menu to leave by; the lists
                // opened from You keep their way back, on the title's line.
                if (!AppTabObserver.isTabRoot(context))
                  AppBackButton()
                else
                  const SizedBox(width: 12),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: colors.accent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        heading,
                        style: GoogleFonts.lora(
                          color: colors.ink,
                          fontSize: 30,
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                        ),
                      ),
                      if (count != null)
                        Text(
                          count == 1
                              ? tr('1 story')
                              : trf('{n} stories', {'n': '$count'}),
                          style: GoogleFonts.publicSans(
                            color: colors.inkSoft,
                            fontSize: 13.5,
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

class _SectionLabel extends StatelessWidget {
  final String label;
  final AppColorScheme colors;
  const _SectionLabel({required this.label, required this.colors});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
    child: Text(
      label.toUpperCase(),
      style: GoogleFonts.publicSans(
        color: colors.accent,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    ),
  );
}

/// One kept story: photo, publisher and time, headline, and the bookmark or
/// thumb that takes it off the list or puts it back.
class _StoryTile extends StatelessWidget {
  final NewsArticle article;
  final AppColorScheme colors;
  final ArticleListKind kind;
  final bool active;
  final VoidCallback onToggle;

  /// Opens the story in the app, among the rest of the list.
  final VoidCallback onOpen;

  const _StoryTile({
    required this.article,
    required this.colors,
    required this.kind,
    required this.active,
    required this.onToggle,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final a = article;
    final hasImage = a.imageUrl != null && a.imageUrl!.trim().isNotEmpty;
    final when = newsTimeAgo(a.displayTime);
    final meta = [a.source, if (when.isNotEmpty) when].join(' · ');
    final updates = (a.eventCount ?? 0) > 1 ? a.eventCount : null;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 92,
                  height: 92,
                  child: hasImage
                      ? LoadingPhoto(
                          url: a.cardImageUrl!,
                          previewUrl: a.thumbnailUrl,
                          fit: BoxFit.cover,
                          memCacheWidth:
                              (92 * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          ground: colors.surface2,
                          errorBuilder: (_) =>
                              _Thumb(colors: colors, source: a.source),
                        )
                      : _Thumb(colors: colors, source: a.source),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.publicSans(
                        color: colors.inkSoft,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      a.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.lora(
                        color: colors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    if (updates != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.timeline_rounded,
                            size: 14,
                            color: colors.accent,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              trf('{n} updates', {'n': '$updates'}),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.publicSans(
                                color: colors.accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: switch (kind) {
                  ArticleListKind.saved =>
                    active ? tr('Remove from saved') : tr('Save again'),
                  ArticleListKind.liked =>
                    active ? tr('Unlike') : tr('Like again'),
                  ArticleListKind.disliked =>
                    active ? tr('Remove dislike') : tr('Dislike again'),
                },
                visualDensity: VisualDensity.compact,
                onPressed: onToggle,
                icon: Icon(
                  active ? _filledIcon(kind) : _outlineIcon(kind),
                  color: active ? colors.accent : colors.inkFaint,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stands in for a missing photo: the publisher's initial on a soft tile.
class _Thumb extends StatelessWidget {
  final AppColorScheme colors;
  final String source;
  const _Thumb({required this.colors, required this.source});

  @override
  Widget build(BuildContext context) => Container(
    color: colors.accentSoft,
    alignment: Alignment.center,
    child: Text(
      source.trim().isEmpty ? '•' : source.trim()[0].toUpperCase(),
      style: GoogleFonts.lora(
        color: colors.accent,
        fontSize: 30,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// A quiet placeholder row shown while the list loads.
class _SkeletonTile extends StatelessWidget {
  final AppColorScheme colors;
  const _SkeletonTile({required this.colors});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              color: colors.surface2,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                bar(90, 10),
                const SizedBox(height: 12),
                bar(double.infinity, 13),
                const SizedBox(height: 8),
                bar(160, 13),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Message({
    required this.colors,
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: colors.accent),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.lora(
              color: colors.ink,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: GoogleFonts.publicSans(
              color: colors.inkSoft,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 22),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                minimumSize: const Size(160, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                actionLabel!,
                style: GoogleFonts.publicSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
