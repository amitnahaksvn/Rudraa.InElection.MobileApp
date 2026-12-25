import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../../core/localization/app_localizations.dart';
import 'ads_config.dart';
import 'direct_ads.dart';
import 'seen_ads.dart';

/// An ad ready to be shown as a feed page.
sealed class FeedAd {
  void dispose() {}
}

class AdMobFeedAd extends FeedAd {
  final NativeAd ad;

  /// The tag it was asked for under, for [SeenAds].
  final String? key;
  AdMobFeedAd(this.ad, {this.key});
  @override
  void dispose() {
    if (key case final key?) SeenAds.release(key);
    ad.dispose();
  }
}

class DirectFeedAd extends FeedAd {
  final DirectAd ad;
  DirectFeedAd(this.ad);
}

/// Keeps up to [target] ads loaded ahead of the reader, so a slot is only ever
/// given an ad that is already there to show. Notifies when one becomes ready.
abstract class FeedAdPool extends ChangeNotifier {
  /// A ready ad, or null when none has loaded (the slot is then left out).
  FeedAd? take();

  /// Starts loading until [target] ads are ready.
  void fill();

  /// The pool the feed uses; replaced in tests.
  static FeedAdPool Function(AdsConfig config) create = (config) =>
      MixedFeedAdPool(config);
}

/// AdMob native ads and direct ads, mixed by [AdsConfig.directSharePercent].
/// A slot AdMob cannot fill takes a direct ad when one is running.
class MixedFeedAdPool extends FeedAdPool {
  final AdsConfig config;
  final Random _random;
  final int target;
  final List<FeedAd> _ready = [];
  int _loading = 0;

  /// AdMob misses since the last ad it gave. From [_failureLimit] on the pool
  /// leaves it alone for [_rest], then tries again.
  int _failuresInARow = 0;
  DateTime? _failedAt;
  static const _failureLimit = 3;
  static const _rest = Duration(minutes: 1);

  /// AdMob answers turned down as repeats since the last one taken; past
  /// [_repeatLimit] the pool waits until a slot asks again.
  int _repeatsInARow = 0;
  static const _repeatLimit = 3;

  /// Direct ads still to be shown before any of them is shown again.
  final List<DirectAd> _directQueue = [];
  bool _disposed = false;
  List<DirectAd>? _direct;
  Future<void>? _directLoad;
  static Future<InitializationStatus>? _sdk;

  /// The app's theme, set by the feed: a native ad is coloured as it loads.
  static bool dark = true;

  MixedFeedAdPool(this.config, {Random? random, this.target = 2})
    : _random = random ?? Random();

  String get _unitId => kIsWeb
      ? ''
      : (Platform.isIOS ? config.iosNativeUnitId : config.androidNativeUnitId);

  bool get _adMob => config.adMobEnabled && _unitId.isNotEmpty;

  DirectAd _nextDirect(List<DirectAd> running) {
    if (_directQueue.isEmpty) {
      _directQueue.addAll(running);
      _directQueue.shuffle(_random);
    }
    return _directQueue.removeLast();
  }

  bool get _resting =>
      _failuresInARow >= _failureLimit &&
      DateTime.now().difference(_failedAt!) < _rest;

  @override
  FeedAd? take() {
    if (_ready.isEmpty) {
      // A pool that stopped, on repeats or on misses, starts when asked again.
      if (_loading == 0 &&
          (_repeatsInARow >= _repeatLimit ||
              _failuresInARow >= _failureLimit)) {
        _repeatsInARow = 0;
        scheduleMicrotask(fill);
      }
      return null;
    }
    final ad = _ready.removeAt(0);
    // Refilled after the caller has placed this one: a direct ad is ready at
    // once, and announcing it from inside take() would re-enter the caller.
    scheduleMicrotask(fill);
    return ad;
  }

  @override
  void fill() {
    if (_disposed) return;
    // Knowing which direct ads run comes first: otherwise the first slots all
    // go to AdMob, whatever share direct ads were given.
    if (config.directEnabled && _direct == null) {
      _directLoad ??= DirectAds.running().then((ads) {
        _direct = ads;
        if (!_disposed) fill();
      });
      return;
    }
    while (_ready.length + _loading < target) {
      final direct = _direct ?? const [];
      final useDirect =
          direct.isNotEmpty &&
          (!_adMob || _random.nextInt(100) < config.directSharePercent);
      if (useDirect) {
        _add(DirectFeedAd(_nextDirect(direct)));
      } else if (_adMob && !_resting && _repeatsInARow < _repeatLimit) {
        _loadAdMob();
      } else {
        return;
      }
    }
  }

  void _add(FeedAd ad) {
    if (_disposed) {
      ad.dispose();
      return;
    }
    _ready.add(ad);
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  bool _notifyScheduled = false;

  void _loadAdMob() {
    _loading++;
    _sdk ??= MobileAds.instance.initialize();
    _sdk!.then((_) {
      if (_disposed) {
        _loading--;
        return;
      }
      final key = SeenAds.newKey();
      NativeAd(
        adUnitId: _unitId,
        request: const AdRequest(),
        // Drawn natively like a story page (AppDelegate / MainActivity).
        factoryId: 'feedStory',
        customOptions: {'dark': dark, 'label': tr('Sponsored'), 'key': key},
        listener: NativeAdListener(
          onAdLoaded: (ad) async {
            final fresh = await SeenAds.allow(key);
            _loading--;
            _failuresInARow = 0;
            if (fresh) {
              _repeatsInARow = 0;
              _add(AdMobFeedAd(ad as NativeAd, key: key));
              return;
            }
            ad.dispose();
            _repeatsInARow++;
            // The slot goes to a direct ad if any runs, else AdMob is asked
            // again.
            final direct = _direct ?? const [];
            if (direct.isNotEmpty) {
              _add(DirectFeedAd(_nextDirect(direct)));
            } else {
              fill();
            }
          },
          onAdImpression: (_) => SeenAds.shown(key),
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            _loading--;
            _failuresInARow++;
            _failedAt = DateTime.now();
            debugPrint('AdMob: no ad ($error)');
            // A slot AdMob could not fill goes to a direct ad if any runs.
            final direct = _direct ?? const [];
            if (direct.isNotEmpty) {
              _add(DirectFeedAd(_nextDirect(direct)));
            } else {
              fill();
            }
          },
        ),
      ).load();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    for (final ad in _ready) {
      ad.dispose();
    }
    _ready.clear();
    super.dispose();
  }
}
