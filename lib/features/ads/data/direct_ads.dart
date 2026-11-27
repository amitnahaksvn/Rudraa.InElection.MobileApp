import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/localization/news_language.dart';
import '../../../core/network/api_client.dart';

/// An ad sold directly (not through AdMob), as `/api/Ads/direct` returns it.
class DirectAd {
  final int id;
  final String advertiser;
  final String title;
  final String? body;
  final String? imageUrl;
  final String ctaLabel;
  final Uri? targetUrl;

  const DirectAd({
    required this.id,
    required this.advertiser,
    required this.title,
    this.body,
    this.imageUrl,
    required this.ctaLabel,
    this.targetUrl,
  });

  factory DirectAd.fromJson(Map<String, dynamic> json) => DirectAd(
    id: (json['id'] as num).toInt(),
    advertiser: json['advertiser'] as String? ?? '',
    title: json['title'] as String? ?? '',
    body: json['body'] as String?,
    imageUrl: json['imageUrl'] as String?,
    ctaLabel: json['ctaLabel'] as String? ?? '',
    targetUrl: Uri.tryParse(json['targetUrl'] as String? ?? ''),
  );
}

/// Fetches the running direct ads and reports their impressions and taps,
/// batched so a scrolling reader is not a request per ad.
class DirectAds {
  static ApiClient client = const ApiClient(
    baseUrl: kBaseUrl,
    timeout: Duration(seconds: 15),
  );

  static Future<List<DirectAd>> running() async {
    try {
      final data =
          await client.getPublic(withNewsLanguage('/api/Ads/direct'))
              as List<dynamic>;
      return data
          .whereType<Map<String, dynamic>>()
          .map(DirectAd.fromJson)
          .where((a) => a.title.isNotEmpty && a.targetUrl != null)
          .toList();
    } catch (error) {
      debugPrint('Direct ads unavailable: $error');
      return const [];
    }
  }

  static final List<Map<String, Object>> _pending = [];
  static Timer? _flush;

  static void impression(DirectAd ad) => _report(ad, 'impression');
  static void click(DirectAd ad) => _report(ad, 'click');

  static void _report(DirectAd ad, String kind) {
    _pending.add({'adId': ad.id, 'kind': kind});
    _flush ??= Timer(const Duration(seconds: 10), flush);
  }

  /// Sends what is pending. Best effort: a lost batch is a few uncounted views.
  static Future<void> flush() async {
    _flush?.cancel();
    _flush = null;
    if (_pending.isEmpty) return;
    final batch = _pending.take(100).toList();
    _pending.removeRange(0, batch.length);
    try {
      await client.post('/api/Ads/events', {'events': batch});
    } catch (error) {
      debugPrint('Ad events not sent: $error');
    }
  }
}
