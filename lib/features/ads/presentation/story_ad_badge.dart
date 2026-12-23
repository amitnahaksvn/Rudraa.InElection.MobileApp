import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob's small ad at the foot of a story that leaves [room] for it. The
/// native view draws itself and its label; the space above keeps it clear of
/// the comment button.
class AdMobStoryBadge extends StatelessWidget {
  final NativeAd ad;

  static const double height = 64;
  static const double _above = 16;

  /// What the ad takes of a story's panel.
  static const double room = height + _above;

  const AdMobStoryBadge({super.key, required this.ad});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: _above),
    child: SizedBox(
      height: height,
      child: AdWidget(key: ObjectKey(ad), ad: ad),
    ),
  );
}
