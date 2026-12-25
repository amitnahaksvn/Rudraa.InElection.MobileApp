import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../../core/localization/app_localizations.dart';
import 'ads_config.dart';
import 'feed_ad_pool.dart';

/// Small AdMob native ads for the story badge, used when no direct ad runs.
/// One per story index, loaded as the reader nears it, from the same unit id
/// in the server's ad config as the full-page ads.
class StoryBadgeAds extends ChangeNotifier {
  final AdsConfig config;
  final Map<int, NativeAd> _loaded = {};
  final Set<int> _asked = {};
  bool _disposed = false;

  /// Ads this many stories from the reader are let go.
  static const int _keep = 4;

  StoryBadgeAds(this.config);

  String get _unitId => kIsWeb
      ? ''
      : (Platform.isIOS ? config.iosNativeUnitId : config.androidNativeUnitId);

  NativeAd? at(int index) => _loaded[index];

  /// Loads an ad for each of [wanted], and drops those far from [current].
  void prepare(Iterable<int> wanted, int current) {
    if (!config.adMobEnabled || _unitId.isEmpty) return;
    bool far(int i) => (i - current).abs() > _keep;
    _loaded.removeWhere((i, ad) {
      if (!far(i)) return false;
      ad.dispose();
      return true;
    });
    _asked.removeWhere(far);
    for (final index in wanted) {
      if (_asked.add(index)) _load(index);
    }
  }

  Future<void> _load(int index) async {
    await MobileAds.instance.initialize();
    if (_disposed) return;
    NativeAd(
      adUnitId: _unitId,
      request: const AdRequest(),
      factoryId: 'storyBadge',
      customOptions: {'dark': MixedFeedAdPool.dark, 'label': tr('Sponsored')},
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          if (_disposed || !_asked.contains(index)) {
            ad.dispose();
            return;
          }
          _loaded[index] = ad as NativeAd;
          notifyListeners();
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          // Asked again when the reader next turns a page near this story.
          _asked.remove(index);
          debugPrint('AdMob: no badge ad ($error)');
        },
      ),
    ).load();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final ad in _loaded.values) {
      ad.dispose();
    }
    _loaded.clear();
    super.dispose();
  }
}
