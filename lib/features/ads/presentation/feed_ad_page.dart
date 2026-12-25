import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/loading_photo.dart';
import '../../news/presentation/widgets/immersive_article_view.dart';
import '../data/direct_ads.dart';
import '../data/feed_ad_pool.dart';

/// An ad as a full page of the feed, between stories, laid out like one: photo
/// on top, then the rounded panel with headline, attribution and text. Still
/// labelled Sponsored, and an ordinary page of the pager, so a swipe moves past
/// it at once.
class FeedAdPage extends StatelessWidget {
  final FeedAd ad;
  final AppColorScheme colors;

  static const labelKey = ValueKey('feed-ad-label');

  const FeedAdPage({super.key, required this.ad, required this.colors});

  /// Whether [ad] puts a photograph behind the feed's header.
  static bool hasPhoto(FeedAd ad) =>
      ad is DirectFeedAd && (ad.ad.imageUrl?.isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) => switch (ad) {
    DirectFeedAd(:final ad) => _DirectAdStory(ad: ad, colors: colors),
    // The native view carries its own layout and label (a video fills it, a
    // picture sits whole in the middle with the words below). It has the screen
    // below the status bar: the feed's header goes while an ad shows, and
    // nothing of ours may sit over an AdMob ad.
    AdMobFeedAd(:final ad) => Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: AdWidget(key: labelKey, ad: ad),
    ),
  };
}

class _DirectAdStory extends StatelessWidget {
  final DirectAd ad;
  final AppColorScheme colors;

  const _DirectAdStory({required this.ad, required this.colors});

  Future<void> _open() async {
    final url = ad.targetUrl;
    if (url == null) return;
    DirectAds.click(ad);
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final dark = colors.bg == AppColorScheme.dark.bg;
    final image = ad.imageUrl;
    final safeTop = MediaQuery.paddingOf(context).top;
    final accent = dark ? ImmersiveArticleView.accent : colors.accent;
    final rule = dark ? Colors.white24 : colors.border;

    return LayoutBuilder(
      builder: (context, constraints) {
        final photoHeight =
            constraints.maxHeight * ImmersiveArticleView.photoHeightFraction;
        final compact =
            constraints.maxHeight < ImmersiveArticleView.compactBelow;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: photoHeight,
                child: image == null || image.isEmpty
                    ? null
                    : Padding(
                        padding: EdgeInsets.only(top: safeTop),
                        child: LoadingPhoto(
                          url: image,
                          imageBuilder: (_, photo) => FramedPhoto(image: photo),
                          ground: colors.surface2,
                        ),
                      ),
              ),
              Expanded(
                child: Container(
                  padding: EdgeInsets.fromLTRB(20, compact ? 10 : 16, 20, 20),
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xB3012A40)
                        : const Color(0xCCFFFFFF),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: dark
                            ? Colors.white.withValues(alpha: 0.15)
                            : colors.border,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ad.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.lora(
                          color: dark ? Colors.white : colors.ink,
                          fontSize: compact
                              ? ImmersiveArticleView.compactHeadlineMaxSize
                              : ImmersiveArticleView.headlineMaxSize,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        [
                          ad.advertiser,
                          tr('Sponsored'),
                        ].where((s) => s.isNotEmpty).join(' · '),
                        key: FeedAdPage.labelKey,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: dark ? Colors.white70 : colors.inkSoft,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Text(
                          ad.body?.trim() ?? '',
                          overflow: TextOverflow.fade,
                          style: GoogleFonts.inter(
                            color: dark ? const Color(0xFFE0EBF0) : colors.ink,
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                      ),
                      Divider(color: rule, height: 1),
                      TextButton.icon(
                        onPressed: _open,
                        style: TextButton.styleFrom(
                          foregroundColor: accent,
                          padding: EdgeInsets.zero,
                        ),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.chevron_right, size: 18),
                        label: Text(ad.ctaLabel),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
