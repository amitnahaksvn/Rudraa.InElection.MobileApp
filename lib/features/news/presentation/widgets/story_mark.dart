import 'package:flutter/painting.dart';

import '../../domain/entities/news_article.dart';

/// The kind of story a reader should be able to tell apart at a glance:
/// critical (breaking) news, and good news.
///
/// One mark per story, and critical wins: a story can be both (an arrest in a
/// notorious case), and it is the urgency that has to come through first.
enum StoryMark {
  critical,
  goodNews;

  /// Red on a light ground, and as the critical pill's fill (white text on it
  /// is 5.9:1).
  static const red = Color(0xFFC92A2A);

  /// Red for a dark ground.
  static const lightRed = Color(0xFFFF6B6B);

  /// Green on a light ground (4.9:1 against white).
  static const green = Color(0xFF2B8A3E);

  /// Green for a dark ground.
  static const lightGreen = Color(0xFF69DB7C);

  /// The critical pill's gradient: a bright red into a deep one.
  static const criticalFrom = Color(0xFFF03E3E);
  static const criticalTo = Color(0xFFB01515);

  /// The good-news pill's gradient: a fresh green into teal.
  static const goodFrom = Color(0xFF37B24D);
  static const goodTo = Color(0xFF0CA678);
}

/// The one mark [article] carries, or null for an ordinary story.
StoryMark? storyMark(NewsArticle article) => article.impact.isCritical
    ? StoryMark.critical
    : article.isGoodNews
    ? StoryMark.goodNews
    : null;
