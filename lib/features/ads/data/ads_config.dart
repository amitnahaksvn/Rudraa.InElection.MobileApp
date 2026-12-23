import 'package:flutter/foundation.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../news/domain/entities/feed_tab.dart';

/// Lets the API decide whether this build shows ads (`/api/AppConfig/ads`,
/// the `Ads` settings section). Set it to false to switch ads off in this
/// build whatever the API says.
const kAdsEnabled = true;

/// Whether and how the feed shows ads, from `/api/AppConfig/ads` so it changes
/// without a release. Off until the API says otherwise (and while offline).
class AdsConfig {
  final bool enabled;
  final int everyN;
  final Set<String> tabs;
  final bool adMobEnabled;
  final String androidNativeUnitId;
  final String iosNativeUnitId;
  final bool directEnabled;
  final int directSharePercent;

  const AdsConfig({
    this.enabled = false,
    this.everyN = 7,
    this.tabs = const {'all', 'good'},
    this.adMobEnabled = false,
    this.androidNativeUnitId = '',
    this.iosNativeUnitId = '',
    this.directEnabled = false,
    this.directSharePercent = 0,
  });

  static const off = AdsConfig();

  factory AdsConfig.fromJson(Map<String, dynamic> json) {
    final n = (json['everyN'] as num?)?.toInt() ?? 7;
    return AdsConfig(
      enabled: json['enabled'] == true,
      everyN: const [5, 7, 10].contains(n) ? n : 7,
      tabs: {
        for (final t in json['tabs'] as List? ?? const [])
          if (t is String) t,
      },
      adMobEnabled: json['adMobEnabled'] == true,
      androidNativeUnitId: json['androidNativeUnitId'] as String? ?? '',
      iosNativeUnitId: json['iosNativeUnitId'] as String? ?? '',
      directEnabled: json['directEnabled'] == true,
      directSharePercent: ((json['directSharePercent'] as num?)?.toInt() ?? 0)
          .clamp(0, 100),
    );
  }

  /// Whether [tab] shows ads. Never on a page of its own (Vitals, Watch Next):
  /// it has no tab key, and would otherwise pass for For You.
  bool showsOn(FeedTab tab) =>
      tab.isFeed &&
      enabled &&
      (adMobEnabled || directEnabled) &&
      tabs.contains(tab.apiValue ?? 'all');

  /// The current configuration; [load] replaces it.
  static final ValueNotifier<AdsConfig> current = ValueNotifier(off);

  static ApiClient client = const ApiClient(
    baseUrl: kBaseUrl,
    timeout: Duration(seconds: 15),
  );

  /// Reads the configuration once per launch. Never throws: no config, no ads.
  static Future<void> load() async {
    try {
      final data =
          await client.getPublic('/api/AppConfig/ads') as Map<String, dynamic>;
      current.value = AdsConfig.fromJson(data);
    } catch (error) {
      debugPrint('Ads config unavailable: $error');
    }
  }
}
