import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';
import '../../../core/notifications/push_notifications.dart';
import '../../../core/storage/onboarding_storage.dart';
import '../../../core/storage/token_storage.dart';
import '../domain/entities/news_article.dart';

/// A story the reader follows: the incident, and what the list shows of it.
class FollowedStory {
  final String incidentId;
  final String name;
  final String? articleId;
  final String? imageUrl;
  final DateTime followedAt;

  const FollowedStory({
    required this.incidentId,
    required this.name,
    this.articleId,
    this.imageUrl,
    required this.followedAt,
  });

  factory FollowedStory.fromJson(Map<String, dynamic> json) => FollowedStory(
    incidentId: json['incidentId'] as String,
    name: json['name'] as String? ?? '',
    articleId: json['articleId'] as String?,
    imageUrl: json['imageUrl'] as String?,
    followedAt:
        DateTime.tryParse(json['followedAt'] as String? ?? '') ??
        DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'incidentId': incidentId,
    'name': name,
    'articleId': articleId,
    'imageUrl': imageUrl,
    'followedAt': followedAt.toUtc().toIso8601String(),
  };

  /// Enough of an article to open the story's chronology from the list.
  NewsArticle get asArticle => NewsArticle(
    id: articleId ?? '',
    title: name,
    summary: '',
    source: '',
    url: '',
    category: 'News',
    incidentId: incidentId,
    incidentName: name,
    imageUrl: imageUrl,
    eventCount: 3,
  );
}

/// What following a story came to.
enum FollowResult {
  /// Following, with alerts.
  followed,

  /// Following, but the device does not allow alerts, so none will arrive
  /// until it does.
  followedWithoutAlerts,

  /// Not a story (no incident), so nothing to follow.
  notAStory,
}

/// The stories the reader follows, and the alerts that come with them.
///
/// Every new high or critical development of a followed story is pushed to
/// the story's topic, `story-{incidentId}`, which this joins for each followed
/// story — so a guest can follow too. A signed-in reader's follows are also
/// kept by the API (`/api/StoryFollows`), so they are the same on every
/// device: [sync] merges the two, and retries any change the API missed.
class StoryFollows {
  static const _followsKey = 'followed_stories';
  static const _pendingUnfollowsKey = 'followed_stories_pending_unfollows';

  /// The language suffix the followed stories' topics were last joined with.
  /// Absent on an install from before language topics, which joined the plain
  /// `story-{id}`.
  static const _joinedSuffixKey = 'followed_stories_topic_suffix';
  static const _base = '/api/StoryFollows';

  /// Must match the API's `PushNotifications:StoryTopicPrefix`, and its
  /// language topics: `story-{id}-hi` for a Hindi reader.
  static String topicOf(String incidentId, {AppLanguage? language}) =>
      'story-$incidentId${PushNotifications.languageSuffix(language)}';

  /// [incidentId]'s topic in every language but the reader's: what is left
  /// when the reader changes language, so a story is followed in one only.
  /// Every language, not just the one before: a join that timed out but
  /// went through anyway can leave this install on a language's topic that
  /// nothing here remembers.
  static Iterable<String> _otherTopics(String incidentId) {
    final current = topicOf(incidentId);
    return PushNotifications.allLanguageSuffixes()
        .map((suffix) => 'story-$incidentId$suffix')
        .where((topic) => topic != current);
  }

  /// [incidentId]'s topic in every language, for an unfollow.
  static Iterable<String> _allTopics(String incidentId) => [
    topicOf(incidentId),
    ..._otherTopics(incidentId),
  ];

  /// Set once every followed story's other-language topics have been left on
  /// this install, for installs stuck on one from before [_otherTopics].
  static const _sweptKey = 'followed_stories_languages_swept';

  /// The followed stories by incident id, for anything that shows them.
  static final ValueNotifier<Map<String, FollowedStory>> follows =
      ValueNotifier(const {});

  /// Unfollows the API has not heard about yet; sent again by [sync].
  static Set<String> _pendingUnfollows = {};

  /// The client the API is called with; tests replace it.
  @visibleForTesting
  static ApiClient client = const ApiClient(timeout: Duration(seconds: 20));

  /// Whether a reader was signed in when the session last changed, so a
  /// sign-in and a sign-out can be told apart.
  static bool _signedIn = false;

  static Future<void> init() async {
    PushNotifications.addLanguageListener(_moveToLanguage);
    // Signing in or out, from any screen: the list follows the account at once
    // rather than on the next launch.
    _signedIn = TokenStorage.isAuthenticated;
    TokenStorage.changes
      ..removeListener(_sessionChanged)
      ..addListener(_sessionChanged);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_followsKey);
    final list = raw == null
        ? const <dynamic>[]
        : (jsonDecode(raw) as List<dynamic>);
    follows.value = {
      for (final item in list)
        if (item is Map<String, dynamic>)
          FollowedStory.fromJson(item).incidentId: FollowedStory.fromJson(item),
    };
    _pendingUnfollows = (prefs.getStringList(_pendingUnfollowsKey) ?? [])
        .toSet();
  }

  static bool isFollowing(String? incidentId) =>
      incidentId != null && follows.value.containsKey(incidentId);

  /// Follows [article]'s story: saved here at once, then the topic joined
  /// (asking for the alerts permission if it has never been asked) and, when
  /// signed in, the API told.
  static Future<FollowResult> follow(NewsArticle article) async {
    final id = article.incidentId;
    if (id == null || id.isEmpty) return FollowResult.notAStory;
    final story = FollowedStory(
      incidentId: id,
      name: (article.incidentName ?? '').trim().isNotEmpty
          ? article.incidentName!.trim()
          : article.title,
      articleId: article.id.isEmpty ? null : article.id,
      imageUrl: article.imageUrl,
      followedAt: DateTime.now(),
    );
    _pendingUnfollows.remove(id);
    await _save({...follows.value, id: story});

    return _inTurn(id, () async {
      final allowed = await PushNotifications.ensurePermission();
      // Unfollowed again while an earlier tap's calls were running: the
      // unfollow queued behind this one does the rest.
      if (!isFollowing(id)) return FollowResult.followed;
      if (allowed) await PushNotifications.joinTopic(topicOf(id));
      if (TokenStorage.isAuthenticated) await _post(story);
      return allowed
          ? FollowResult.followed
          : FollowResult.followedWithoutAlerts;
    });
  }

  static Future<void> unfollow(String incidentId) async {
    final next = {...follows.value}..remove(incidentId);
    _pendingUnfollows.add(incidentId);
    await _save(next);
    await _inTurn(incidentId, () async {
      if (isFollowing(incidentId)) return;
      for (final topic in _allTopics(incidentId)) {
        await PushNotifications.leaveTopic(topic);
      }
      if (TokenStorage.isAuthenticated) await _delete(incidentId);
    });
  }

  /// The topic and API calls for each story, one tap's after another's.
  static final Map<String, Future<void>> _turns = {};

  /// Runs [task] once every earlier tap's calls for [incidentId] are done.
  ///
  /// The list changes at once on each tap, but its calls take seconds; run
  /// side by side, a quick follow, unfollow, follow could finish on the
  /// leave and stay off the story's topic while the bell shows it followed.
  /// One at a time, each sees where the reader ended up and does only that.
  static Future<T> _inTurn<T>(String incidentId, Future<T> Function() task) {
    final result = (_turns[incidentId] ?? Future<void>.value()).then(
      (_) => task(),
    );
    final done = result.then<void>((_) {}, onError: (_) {});
    _turns[incidentId] = done;
    done.whenComplete(() {
      if (identical(_turns[incidentId], done)) _turns.remove(incidentId);
    });
    return result;
  }

  /// Brings this device, its topics and the API in line: on launch and when
  /// the reader signs in. Signed in, the API's list and this device's are
  /// merged — a story followed as a guest is carried into the account — and
  /// unfollows the API missed are sent again. Then every followed story's
  /// topic is joined (harmless when already on it).
  static Future<void> sync() =>
      // A sign-in starts one; a caller asking at the same moment shares it
      // rather than posting every follow twice.
      _syncing ??= _sync().whenComplete(() => _syncing = null);

  static Future<void>? _syncing;

  /// Forgets the session listener and any sync in flight, for a test that
  /// starts over.
  @visibleForTesting
  static void debugReset() {
    TokenStorage.changes.removeListener(_sessionChanged);
    _syncing = null;
    _signedIn = false;
  }

  static Future<void> _sync() async {
    if (TokenStorage.isAuthenticated) {
      try {
        final unfollowed = _pendingUnfollows.toSet();
        for (final id in unfollowed) {
          await _delete(id);
        }
        final data = await client.get(_base) as List<dynamic>;
        final remote = {
          for (final item in data.whereType<Map<String, dynamic>>())
            FollowedStory.fromJson(item).incidentId: FollowedStory.fromJson(
              item,
            ),
        };
        for (final story in follows.value.values) {
          if (!remote.containsKey(story.incidentId)) await _post(story);
        }
        remote.removeWhere(
          (id, _) => unfollowed.contains(id) || _pendingUnfollows.contains(id),
        );
        await _save({...remote, ...follows.value});
      } catch (error) {
        debugPrint('Could not sync followed stories: $error');
      }
    }
    if (follows.value.isEmpty) return;
    if (!await PushNotifications.ensurePermission()) return;
    final prefs = await SharedPreferences.getInstance();
    final joined = prefs.getString(_joinedSuffixKey) ?? '';
    final suffix = PushNotifications.languageSuffix();
    final sweep = joined != suffix || !(prefs.getBool(_sweptKey) ?? false);
    var left = true;
    for (final id in follows.value.keys) {
      // Never on two languages' topics of one story: each update would arrive
      // twice, one of them in a language the reader has left.
      if (sweep) {
        for (final topic in _otherTopics(id)) {
          if (!await PushNotifications.leaveTopic(topic)) left = false;
        }
      }
      await PushNotifications.joinTopic(topicOf(id));
    }
    // Only once every old topic is left: one that failed is tried again on
    // the next launch, rather than forgotten while its alerts keep coming.
    if (left) {
      await prefs.setString(_joinedSuffixKey, suffix);
      await prefs.setBool(_sweptKey, true);
    }
  }

  static void _sessionChanged() {
    final signedIn = TokenStorage.isAuthenticated;
    if (signedIn == _signedIn) return;
    _signedIn = signedIn;
    if (signedIn) {
      unawaited(sync());
    } else {
      unawaited(signedOut());
    }
  }

  /// The account's follows leave this device with the account: the list is
  /// emptied and their alerts stop. They stay on the account, and come back
  /// when the reader signs in again.
  static Future<void> signedOut() async {
    final ids = follows.value.keys.toList();
    _pendingUnfollows = {};
    await _save(const {});
    for (final id in ids) {
      for (final topic in _allTopics(id)) {
        await PushNotifications.leaveTopic(topic);
      }
    }
  }

  /// Leaves each followed story's topic in every other language and joins it in the
  /// reader's language now, so its updates arrive in that language and once.
  static Future<void> _moveToLanguage(AppLanguage previous) async {
    if (follows.value.isEmpty) return;
    if (!await PushNotifications.ensurePermission()) return;
    var left = true;
    for (final id in follows.value.keys) {
      for (final topic in _otherTopics(id)) {
        if (!await PushNotifications.leaveTopic(topic)) left = false;
      }
      await PushNotifications.joinTopic(topicOf(id));
    }
    // A leave that failed (offline, or no APNs token yet) keeps the old
    // suffix saved, so the next sync leaves that language's topics again.
    // Saved as done regardless, the story kept sending in the old language.
    if (!left) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_joinedSuffixKey, PushNotifications.languageSuffix());
  }

  static Future<void> _post(FollowedStory story) async {
    try {
      await client.post(_base, {
        'incidentId': story.incidentId,
        'name': story.name,
        'articleId': story.articleId,
        'imageUrl': story.imageUrl,
      });
    } catch (error) {
      // Carried by the next sync, which posts every local follow the API lacks.
      debugPrint('Could not save the follow of ${story.incidentId}: $error');
    }
  }

  static Future<void> _delete(String incidentId) async {
    try {
      await client.delete('$_base/${Uri.encodeComponent(incidentId)}');
      _pendingUnfollows.remove(incidentId);
      await _savePending();
    } catch (error) {
      debugPrint('Could not remove the follow of $incidentId: $error');
    }
  }

  static Future<void> _save(Map<String, FollowedStory> next) async {
    follows.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _followsKey,
      jsonEncode(next.values.map((s) => s.toJson()).toList()),
    );
    await _savePending();
  }

  static Future<void> _savePending() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_pendingUnfollowsKey, _pendingUnfollows.toList());
  }
}
