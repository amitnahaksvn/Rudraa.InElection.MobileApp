import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../core/branding/app_brand.dart';
import '../domain/entities/news_article.dart';
import '../../../core/localization/app_localizations.dart';

/// The picture that goes out with a shared story: the photo, who reported it,
/// the headline and the summary, signed with the app's name — the story as
/// this app tells it, readable in the chat it lands in before anyone taps.
///
/// Drawn at a fixed phone-card size so every share looks the same whatever the
/// sender's screen, and so the summary can be clipped to fit rather than
/// growing the image.
class ShareCard extends StatelessWidget {
  final NewsArticle article;

  /// The story photo, already decoded; null draws the card without one.
  final ui.Image? photo;

  /// The app icon, already decoded; null leaves just the name in the footer.
  final ui.Image? appIcon;

  const ShareCard({super.key, required this.article, this.photo, this.appIcon});

  /// Logical size of the card. Rendered at [pixelRatio], so 1080 × 1920.
  static const Size size = Size(360, 640);
  static const double pixelRatio = 3;

  static const _background = Color(0xFF002336);
  static const _accent = Color(0xFF86E6F2);
  static const _ink = Color(0xFFFFFFFF);
  static const _body = Color(0xFFC9DCE5);
  static const _muted = Color(0xFF7F9AAA);

  @override
  Widget build(BuildContext context) {
    final summary = article.summary.trim() == article.title.trim()
        ? ''
        : article.summary.trim();
    final date = article.publishedAt ?? article.eventDate;
    return SizedBox.fromSize(
      size: size,
      child: ColoredBox(
        color: _background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 270,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photo != null)
                    RawImage(image: photo, fit: BoxFit.cover)
                  else
                    const ColoredBox(color: Color(0xFF0B3A54)),
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 7, 16, 7),
                      decoration: const BoxDecoration(
                        color: _background,
                        borderRadius: BorderRadius.only(
                          topRight: Radius.circular(14),
                        ),
                      ),
                      child: Text(
                        article.source,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                        height: 1.22,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (summary.isNotEmpty)
                      Expanded(
                        child: Text(
                          summary,
                          overflow: TextOverflow.fade,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: _body,
                            height: 1.45,
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  if (appIcon != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: SizedBox.square(
                        dimension: 20,
                        child: RawImage(image: appIcon, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      trf('Read the full story on {app}', {'app': kAppName}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _accent,
                      ),
                    ),
                  ),
                  if (date != null)
                    Text(
                      DateFormat('d MMM y').format(date.toLocal()),
                      style: GoogleFonts.inter(fontSize: 11, color: _muted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders the share card for [article] to PNG bytes, off screen.
///
/// Images are decoded up front and handed to the card, because an image
/// widget in a tree that is laid out and painted once, with no frames after,
/// would still be waiting for its download when the picture is taken. The
/// photo gets [photoTimeout]; a story whose photo is slow or broken is still
/// shared, just drawn without it.
Future<Uint8List> renderShareCard(
  NewsArticle article, {
  Duration photoTimeout = const Duration(seconds: 6),
}) async {
  final url = article.imageUrl;
  final photo = url == null || !article.hasFetchableImage
      ? null
      : await _decode(CachedNetworkImageProvider(url), photoTimeout);
  final icon = await _decode(
    const AssetImage('assets/branding/app_icon.png'),
    const Duration(seconds: 2),
  );
  try {
    return await captureWidget(
      ShareCard(article: article, photo: photo, appIcon: icon),
      size: ShareCard.size,
      pixelRatio: ShareCard.pixelRatio,
    );
  } finally {
    photo?.dispose();
    icon?.dispose();
  }
}

/// The decoded image [provider] resolves to, or null if it fails or takes
/// longer than [timeout].
Future<ui.Image?> _decode(ImageProvider provider, Duration timeout) async {
  final completer = Completer<ui.Image?>();
  final stream = provider.resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) {
      if (!completer.isCompleted) completer.complete(info.image.clone());
      info.dispose();
    },
    onError: (_, _) {
      if (!completer.isCompleted) completer.complete(null);
    },
  );
  stream.addListener(listener);
  try {
    return await completer.future.timeout(timeout, onTimeout: () => null);
  } finally {
    stream.removeListener(listener);
  }
}

/// Lays out and paints [widget] in a tree of its own, never shown, and returns
/// it as PNG bytes of [size] × [pixelRatio].
Future<Uint8List> captureWidget(
  Widget widget, {
  required Size size,
  double pixelRatio = 3,
}) async {
  final view =
      WidgetsBinding.instance.platformDispatcher.implicitView ??
      WidgetsBinding.instance.platformDispatcher.views.first;
  final boundary = RenderRepaintBoundary();
  final renderView = RenderView(
    view: view,
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints.tight(size),
      physicalConstraints: BoxConstraints.tight(size * pixelRatio),
      devicePixelRatio: pixelRatio,
    ),
    child: RenderPositionedBox(child: boundary),
  );
  final pipelineOwner = PipelineOwner()..rootNode = renderView;
  renderView.prepareInitialFrame();

  final buildOwner = BuildOwner(focusManager: FocusManager());
  final root = RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
    child: MediaQuery(
      data: MediaQueryData(size: size, devicePixelRatio: pixelRatio),
      child: Directionality(textDirection: TextDirection.ltr, child: widget),
    ),
  ).attachToRenderTree(buildOwner);

  try {
    buildOwner
      ..buildScope(root)
      ..finalizeTree();
    pipelineOwner
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();

    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    // Unmount so the tree's elements and render objects are released.
    RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
    ).attachToRenderTree(buildOwner, root);
    buildOwner.finalizeTree();
  }
}
