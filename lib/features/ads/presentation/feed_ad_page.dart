import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../reels/presentation/widgets/reel_top_bar.dart';
import '../data/direct_ads.dart';
import '../data/feed_ad_pool.dart';

/// An ad as a full page of the feed, between stories. Clearly labelled, and
/// nothing about it holds the reader: it is an ordinary page of the pager, so
/// a swipe moves past it at once.
class FeedAdPage extends StatelessWidget {
  final FeedAd ad;
  final AppColorScheme colors;

  static const labelKey = ValueKey('feed-ad-label');

  const FeedAdPage({super.key, required this.ad, required this.colors});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + ReelTopBar.contentHeight;
    return ColoredBox(
      color: colors.page,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, top, 20, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  key: labelKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface2,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    tr('Sponsored'),
                    style: AppTypography.mono(colors.inkFaint, size: 11),
                  ),
                ),
                if (ad case DirectFeedAd(:final ad)) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ad.advertiser,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(colors.inkFaint, size: 11),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Expanded(
              child: switch (ad) {
                AdMobFeedAd(:final ad) => Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 320,
                      maxWidth: 420,
                      minHeight: 320,
                      maxHeight: 420,
                    ),
                    child: AdWidget(ad: ad),
                  ),
                ),
                DirectFeedAd(:final ad) => _DirectAdBody(
                  ad: ad,
                  colors: colors,
                ),
              },
            ),
            Center(
              child: Text(
                tr('Swipe up to continue'),
                style: AppTypography.body(colors.inkFaint, size: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DirectAdBody extends StatelessWidget {
  final DirectAd ad;
  final AppColorScheme colors;

  const _DirectAdBody({required this.ad, required this.colors});

  Future<void> _open() async {
    final url = ad.targetUrl;
    if (url == null) return;
    DirectAds.click(ad);
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final image = ad.imageUrl;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (image != null && image.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 3 / 2,
                child: CachedNetworkImage(
                  imageUrl: image,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => Container(color: colors.surface2),
                  errorWidget: (_, _, _) => Container(color: colors.surface2),
                ),
              ),
            ),
          const SizedBox(height: 18),
          Text(
            ad.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.headline(colors.ink, size: 22),
          ),
          if (ad.body case final body? when body.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              body,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body(
                colors.inkSoft,
                size: 15,
              ).copyWith(height: 1.45),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _open,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              minimumSize: const Size.fromHeight(46),
            ),
            child: Text(ad.ctaLabel),
          ),
        ],
      ),
    );
  }
}
