import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/header_buttons.dart';
import '../../data/story_follows.dart';
import '../../domain/entities/news_article.dart';

/// Follows or unfollows [article]'s story, and says what that did.
Future<void> toggleFollow(BuildContext context, NewsArticle article) async {
  final id = article.incidentId;
  if (id == null) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (StoryFollows.isFollowing(id)) {
    await StoryFollows.unfollow(id);
    messenger?.showSnackBar(
      SnackBar(content: Text(tr('You will no longer get updates on this story.'))),
    );
    return;
  }
  final result = await StoryFollows.follow(article);
  messenger?.showSnackBar(
    SnackBar(
      content: Text(
        result == FollowResult.followedWithoutAlerts
            ? tr('Following. Turn on notifications for this app in your device settings to get its updates.')
            : tr('Following. You will be notified of every major development in this story.'),
      ),
    ),
  );
}

/// Follows or unfollows the story, from its chronology's header: a round bell,
/// outlined while the story is not followed and filled once it is.
///
/// A button, not a labelled pill: with "Follow" written out in Telugu or Odia
/// it took half the header and squeezed the story's name beside it into a
/// column of a word or two to a line. The tooltip and the screen reader still
/// say which it is.
class FollowStoryButton extends StatelessWidget {
  final NewsArticle article;

  const FollowStoryButton({super.key, required this.article});

  static const Key buttonKey = ValueKey('followStory');

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return ValueListenableBuilder(
      valueListenable: StoryFollows.follows,
      builder: (context, _, _) {
        final on = StoryFollows.isFollowing(article.incidentId);
        return HeaderButton(
          key: buttonKey,
          icon: on
              ? Icons.notifications_active_rounded
              : Icons.notifications_none_rounded,
          tooltip: on ? tr('Unfollow this story') : tr('Follow this story'),
          color: c.accent,
          selected: on,
          onSelected: c.onAccent,
          onPressed: () => toggleFollow(context, article),
        );
      },
    );
  }
}

/// A bell that follows the story, for a row with no room for words.
class FollowStoryBell extends StatelessWidget {
  final NewsArticle article;
  final Color color;

  const FollowStoryBell({super.key, required this.article, required this.color});

  static const Key bellKey = ValueKey('followStoryBell');

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: StoryFollows.follows,
    builder: (context, _, _) {
      final on = StoryFollows.isFollowing(article.incidentId);
      // No taller than the row's own icons: the feed panel is laid out to
      // the pixel, so the bell borrows the row's height rather than adding to
      // it; the row's padding makes up the rest of the tap target.
      return Tooltip(
        message: on ? tr('Unfollow this story') : tr('Follow this story'),
        child: Semantics(
          button: true,
          toggled: on,
          label: on ? tr('Unfollow this story') : tr('Follow this story'),
          excludeSemantics: true,
          child: InkResponse(
            key: bellKey,
            radius: 20,
            onTap: () => toggleFollow(context, article),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                on
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                color: color,
                size: 19,
              ),
            ),
          ),
        ),
      );
    },
  );
}
