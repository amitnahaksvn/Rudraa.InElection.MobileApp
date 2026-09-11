import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/storage/token_storage.dart';
import '../../auth/presentation/pages/phone_page.dart';
import '../../reels/presentation/bloc/reel_bloc.dart';
import '../../reels/presentation/bloc/reel_event.dart';
import '../domain/entities/news_article.dart';

/// Keeps the reading route (and its current page) alive while signing in.
Future<void> interactWithArticle(
  BuildContext context,
  NewsArticle article, {
  required bool save,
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
                save ? Icons.bookmark_border : Icons.favorite_border,
                size: 32,
              ),
              const SizedBox(height: 16),
              Text(
                save ? 'Keep this story for later' : 'Like this story',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Sign in to keep your likes and saved articles across devices. Reading and sharing are always open.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, true),
                child: const Text('Continue to sign in'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext, false),
                child: const Text('Keep reading'),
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
    bloc.add(ReelInteractionsRequested(pendingArticle: article, save: save));
    return;
  }
  if (!bloc.isClosed) {
    bloc.add(save ? ReelSaveToggled(article) : ReelLikeToggled(article));
  }
}

String articleShareText(NewsArticle article) => [
  article.title,
  if (article.source.isNotEmpty) article.source,
  if (Uri.tryParse(article.url) case final uri?
      when (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty)
    article.url,
].join('\n\n');

Future<void> shareArticle(BuildContext context, NewsArticle article) async {
  final box = context.findRenderObject() as RenderBox?;
  try {
    await SharePlus.instance.share(
      ShareParams(
        text: articleShareText(article),
        subject: article.title,
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open sharing. Please try again.'),
      ),
    );
  }
}
