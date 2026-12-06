import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob's small ad at the foot of a story that has neither "Why it matters"
/// nor "Story so far". The native view draws itself and its label; the room
/// above keeps it clear of the comment button.
class AdMobStoryBadge extends StatelessWidget {
  final NativeAd ad;

  static const double height = 64;

  const AdMobStoryBadge({super.key, required this.ad});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: SizedBox(
      height: height,
      child: AdWidget(key: ObjectKey(ad), ad: ad),
    ),
  );
}
