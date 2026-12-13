import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../data/story_follows.dart';
import '../widgets/story_timeline_sheet.dart';
import '../../../../core/localization/english_date.dart';
import '../../../../core/widgets/app_back_button.dart';

/// The stories the reader follows: tap one for its chronology, or unfollow.
class FollowedStoriesPage extends StatelessWidget {
  const FollowedStoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      appBar: AppBar(
        backgroundColor: c.page,
        foregroundColor: c.ink,
        leading: appBarBack(context),
        title: Text(
          tr('Followed stories'),
          style: GoogleFonts.publicSans(fontWeight: FontWeight.w700),
        ),
      ),
      body: ValueListenableBuilder(
        valueListenable: StoryFollows.follows,
        builder: (context, follows, _) {
          final stories = follows.values.toList()
            ..sort((a, b) => b.followedAt.compareTo(a.followedAt));
          if (stories.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 40,
                      color: c.inkFaint,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr('No followed stories yet'),
                      style: GoogleFonts.publicSans(
                        color: c.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        'Tap the bell on a story so far, and you will be notified of every major development.',
                      ),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.publicSans(
                        color: c.inkSoft,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: stories.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
            itemBuilder: (context, i) {
              final story = stories[i];
              return ListTile(
                key: ValueKey('followed:${story.incidentId}'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                leading: CircleAvatar(
                  backgroundColor: c.accentSoft,
                  child: Icon(Icons.timeline_rounded, color: c.accent),
                ),
                title: Text(
                  story.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.publicSans(
                    color: c.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  trf('Following since {date}', {
                    'date': englishDate(
                      'd MMM y',
                    ).format(story.followedAt.toLocal()),
                  }),
                  style: GoogleFonts.publicSans(
                    color: c.inkSoft,
                    fontSize: 12.5,
                  ),
                ),
                trailing: TextButton(
                  onPressed: () => StoryFollows.unfollow(story.incidentId),
                  child: Text(tr('Unfollow')),
                ),
                onTap: () => showStoryTimeline(context, story.asArticle),
              );
            },
          );
        },
      ),
    );
  }
}
