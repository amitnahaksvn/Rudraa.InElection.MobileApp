import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/news/domain/entities/feed_tab.dart';
import '../../features/news/domain/entities/news_article.dart';

/// Persists the most recent fetched stories per feed tab locally so readers on
/// patchy or offline connections still see their latest stories instead of an
/// empty error screen.
class OfflineFeedCache {
  static const String _prefix = 'offline_feed_v1_';
  static const int maxArticlesPerTab = 25;

  static String _key(FeedTab tab, {String? scope}) =>
      '$_prefix${tab.name}${scope == null || scope.isEmpty ? '' : '_$scope'}';

  /// Saves up to [maxArticlesPerTab] articles for [tab]. Never throws.
  static Future<void> save(
    FeedTab tab,
    List<NewsArticle> articles, {
    String? scope,
  }) async {
    if (articles.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'savedAt': DateTime.now().toUtc().toIso8601String(),
        'items': [
          for (final a in articles.take(maxArticlesPerTab)) a.toJson(),
        ],
      };
      await prefs.setString(_key(tab, scope: scope), jsonEncode(payload));
    } catch (error) {
      debugPrint('OfflineFeedCache save skipped: $error');
    }
  }

  /// Loads cached stories for [tab], or `null` when none have been saved yet.
  static Future<({List<NewsArticle> items, DateTime? savedAt})?> load(
    FeedTab tab, {
    String? scope,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(tab, scope: scope));
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final list = map['items'] as List<dynamic>? ?? const [];
      final items = [
        for (final item in list)
          if (item is Map<String, dynamic>) NewsArticle.fromJson(item),
      ];
      if (items.isEmpty) return null;
      final savedAt = DateTime.tryParse(map['savedAt'] as String? ?? '');
      return (items: items, savedAt: savedAt);
    } catch (error) {
      debugPrint('OfflineFeedCache load skipped: $error');
      return null;
    }
  }

  /// Clears cached feed snapshots (for example, on language switch).
  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_prefix)).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }
}
