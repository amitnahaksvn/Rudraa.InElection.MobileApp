import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/civic_widgets.dart';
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

/// "Follow" / "Following" for the story's chronology.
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
        return Semantics(
          button: true,
          toggled: on,
          child: Material(
            color: on ? c.accent : Colors.transparent,
            shape: StadiumBorder(side: BorderSide(color: c.accent)),
            child: InkWell(
              key: buttonKey,
              customBorder: const StadiumBorder(),
              onTap: () => toggleFollow(context, article),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    Icon(
                      on
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      size: 16,
                      color: on ? c.onAccent : c.accent,
                    ),
                    Text(
                      on ? tr('Following') : tr('Follow'),
                      style: GoogleFonts.publicSans(
                        color: on ? c.onAccent : c.accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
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
