import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import '../../../auth/presentation/pages/phone_page.dart';
import '../../../reels/presentation/bloc/reel_event.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../article_actions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../../data/repositories/news_interaction_repository.dart';
import '../../domain/entities/news_article.dart';
import '../widgets/news_feed_card.dart';

/// Which of the user's two lists to show.
enum ArticleListKind { saved, liked }

/// The user's saved or liked articles, reached from the You tab.
///
/// Reads the lists from the API rather than from feed state, so they include
/// items saved on another device or in an earlier session — and items whose
/// story has since aged out of the live feed entirely.
class SavedArticlesPage extends StatefulWidget {
  final ArticleListKind kind;
  final NewsInteractionRepository? repository;
  final WidgetBuilder? signInBuilder;

  const SavedArticlesPage({
    super.key,
    required this.kind,
    this.repository,
    this.signInBuilder,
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
      : widget.kind == ArticleListKind.saved
      ? _repo.getSaved()
      : _repo.getLiked();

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

  String get _title => widget.kind == ArticleListKind.saved
      ? 'Saved articles'
      : 'Liked articles';

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ReelBloc, ReelState>(
      builder: (context, state) {
        final colors = civicColors(context);

        return Scaffold(
          backgroundColor: colors.bg,
          appBar: AppBar(
            backgroundColor: colors.bg,
            surfaceTintColor: colors.bg,
            elevation: 0,
            iconTheme: IconThemeData(color: colors.ink),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 18),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Text(
              _title,
              style: AppTypography.headline(colors.ink, size: 17),
            ),
          ),
          body: FutureBuilder<List<NewsArticle>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accent,
                  ),
                );
              }

              if (!TokenStorage.isAuthenticated) {
                return _Message(
                  colors: colors,
                  icon: Icons.lock_outline,
                  title: TokenStorage.sessionExpired
                      ? 'Session expired'
                      : 'Sign in to see your list',
                  body: TokenStorage.sessionExpired
                      ? 'Sign in again to access your saved and liked articles.'
                      : 'Your saved and liked articles stay with your account.',
                  actionLabel: 'Sign in',
                  onAction: _signIn,
                );
              }

              if (snap.hasError) {
                final expired =
                    snap.error is ApiException &&
                    (snap.error as ApiException).statusCode == 401;
                return _Message(
                  colors: colors,
                  icon: Icons.cloud_off_outlined,
                  title: "Couldn't load your list",
                  // An expired session is by far the likeliest cause here, and
                  // it isn't obvious from a generic network message.
                  body: expired
                      ? 'Your session has expired. Sign in again to see your ${_title.toLowerCase()}.'
                      : 'Check your connection and try again.',
                  actionLabel: expired ? 'Sign in' : 'Retry',
                  onAction: expired ? _signIn : _refresh,
                );
              }

              final items = snap.data ?? const <NewsArticle>[];
              if (items.isEmpty) {
                return _Message(
                  colors: colors,
                  icon: widget.kind == ArticleListKind.saved
                      ? Icons.bookmark_border
                      : Icons.favorite_border,
                  title: widget.kind == ArticleListKind.saved
                      ? 'Nothing saved yet'
                      : 'Nothing liked yet',
                  body: widget.kind == ArticleListKind.saved
                      ? 'Tap Save on a story in the feed and it will show up here.'
                      : 'Tap Like on a story in the feed and it will show up here.',
                );
              }

              return RefreshIndicator(
                onRefresh: _refresh,
                color: colors.accent,
                backgroundColor: colors.surface,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, i) {
                    final a = items[i];
                    return NewsFeedCard(
                      article: a,
                      colors: colors,
                      isLiked: state.isLiked(a.id),
                      isSaved: state.isSaved(a.id),
                      onLike: () =>
                          interactWithArticle(context, a, save: false),
                      onSave: () => interactWithArticle(context, a, save: true),
                    );
                  },
                ),
              );
            },
          ),
        );
      },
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: colors.inkFaint.withValues(alpha: 0.8)),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMed(colors.inkSoft, size: 15),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: AppTypography.body(colors.inkFaint, size: 13),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              GestureDetector(
                onTap: onAction,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    actionLabel!,
                    style: AppTypography.bodyMed(colors.onAccent, size: 14),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
