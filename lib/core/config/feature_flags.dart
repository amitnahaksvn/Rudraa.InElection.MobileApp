import 'package:flutter/foundation.dart';

import '../constants/api_constants.dart';
import '../network/api_client.dart';

/// Server-driven rollout switches for civic modules that are already built in
/// this binary, loaded from `/api/AppConfig/features` so they can be enabled
/// per release window (for example, Manifesto Tracker or Schemes ahead of a
/// state election) without shipping a new store build.
///
/// Every flag defaults to `false` (matching the existing compile-time posture)
/// whenever the endpoint is absent or unreachable.
class FeatureFlags {
  final bool manifestoTracker;
  final bool governmentSchemes;
  final bool politicalFunding;
  final bool weeklyPoliticsCard;
  final bool comments;
  final bool watchNext;
  final bool candidateCompare;
  final bool voterChecklist;
  final bool dataSaver;
  final bool sourceComparison;
  final bool offlineFeed;

  const FeatureFlags({
    this.manifestoTracker = false,
    this.governmentSchemes = false,
    this.politicalFunding = false,
    this.weeklyPoliticsCard = false,
    this.comments = false,
    this.watchNext = false,
    this.candidateCompare = false,
    this.voterChecklist = false,
    this.dataSaver = false,
    this.sourceComparison = false,
    this.offlineFeed = false,
  });

  static const defaults = FeatureFlags();

  factory FeatureFlags.fromJson(Map<String, dynamic> json) => FeatureFlags(
    manifestoTracker: json['manifestoTracker'] == true,
    governmentSchemes: json['governmentSchemes'] == true,
    politicalFunding: json['politicalFunding'] == true,
    weeklyPoliticsCard: json['weeklyPoliticsCard'] == true,
    comments: json['comments'] == true,
    watchNext: json['watchNext'] == true,
    candidateCompare: json['candidateCompare'] == true,
    voterChecklist: json['voterChecklist'] == true,
    dataSaver: json['dataSaver'] == true,
    sourceComparison: json['sourceComparison'] == true,
    offlineFeed: json['offlineFeed'] == true,
  );

  /// Live feature configuration; [load] replaces it once the server answers.
  static final ValueNotifier<FeatureFlags> current = ValueNotifier(defaults);

  static ApiClient client = const ApiClient(
    baseUrl: kBaseUrl,
    timeout: Duration(seconds: 15),
  );

  /// Fetches `/api/AppConfig/features` once per launch. Never throws: if the
  /// backend has not enabled this endpoint yet (404) or is offline, [defaults]
  /// remain active.
  static Future<void> load() async {
    try {
      final data = await client.getPublic('/api/AppConfig/features');
      if (data is Map<String, dynamic>) {
        current.value = FeatureFlags.fromJson(data);
      }
    } catch (error) {
      debugPrint('Feature flags unavailable (using defaults): $error');
    }
  }

  @visibleForTesting
  static void debugReset() => current.value = defaults;
}
