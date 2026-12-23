import 'package:flutter/material.dart';
import '../../../core/analytics/analytics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/branding/app_brand.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/presentation/pages/phone_page.dart';
import '../../reels/presentation/bloc/reel_bloc.dart';
import '../../reels/presentation/bloc/reel_event.dart';
import '../domain/article_link.dart';
import '../domain/entities/news_article.dart';
import '../../../core/localization/app_localizations.dart';

/// Likes, dislikes ([dislike]) or saves ([save]) [article], asking a guest to
/// sign in first. Keeps the reading route (and its current page) alive while
/// signing in.
Future<void> interactWithArticle(
  BuildContext context,
  NewsArticle article, {
  required bool save,
  bool dislike = false,
}) async {
  final bloc = context.read<ReelBloc>();
  if (!TokenStorage.isAuthenticated) {
    final proceed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                save
                    ? Icons.bookmark_border
                    : dislike
                    ? Icons.thumb_down_outlined
                    : Icons.thumb_up_outlined,
                size: 32,
              ),
              const SizedBox(height: 16),
              Text(
                save
                    ? tr('Keep this story for later')
                    : dislike
                    ? tr('Dislike this story')
                    : tr('Like this story'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  'Sign in to keep your likes and saved articles across devices. Reading and sharing are always open.',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                child: Text(tr('Continue to sign in')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                child: Text(tr('Keep reading')),
              ),
            ],
          ),
        ),
      ),
    );
    if (proceed != true || !context.mounted) return;
    final signedIn = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const PhonePage()));
    if (signedIn != true || !context.mounted) return;
    // The bloc loads existing interactions before applying this pending intent.
    bloc.add(
      ReelInteractionsRequested(
        pendingArticle: article,
        save: save,
        dislike: dislike,
      ),
    );
    return;
  }
  if (!bloc.isClosed) {
    bloc.add(
      save
          ? ReelSaveToggled(article)
          : dislike
          ? ReelDislikeToggled(article)
          : ReelLikeToggled(article),
    );
  }
}

/// The message that goes with a shared story: the headline, our link, and
/// whose it is — short, because the recipient's app draws a preview of the
/// story from the link.
///
/// The link is ours rather than the publisher's. Sharing the source URL sent
/// the recipient to a page that knows nothing about this app — no timeline, no
/// saving, no way back — and threw away the one thing the sender was actually
/// passing on, which is a story as this app tells it. [ArticleLink] still gets
/// a recipient without the app to the publisher, one tap further on.
String articleShareText(NewsArticle article) => [
  article.title,
  if (article.id.isNotEmpty) ArticleLink.share(article.id).toString(),
  kShareSignature,
].join('\n');

/// The last line of every shared message.
const String kShareSignature = '- via $kAppName';

/// Shares [article] as [articleShareText]: its headline, our link and the
/// signature, and no picture.
///
/// The story used to go out as a picture of its card with this text as the
/// caption, but several apps (WhatsApp on iPhone the plainest case) keep the
/// picture and quietly drop the caption, so the recipient got a screenshot
/// with no way to the story. Sent as text the link always arrives, and chat
/// apps draw their own preview of it (photo, headline, summary) from the
/// landing page's Open Graph tags, which is the picture the card was there to
/// provide.
Future<void> shareArticle(BuildContext context, NewsArticle article) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  Analytics.share(article.id);
  try {
    await SharePlus.instance.share(
      ShareParams(
        text: articleShareText(article),
        subject: article.title,
        sharePositionOrigin: origin,
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Could not open sharing. Please try again.'))),
    );
  }
}
