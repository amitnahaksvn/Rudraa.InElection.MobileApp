import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../core/branding/app_brand.dart';
import '../domain/entities/news_article.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/english_date.dart';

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

  /// The photo's height when the text leaves it room, and the least it gives
  /// up to a long summary.
  static const double _photoHeight = 270;

  /// The footer row (icon, padding) and the space around the headline, as the
  /// layout below sets them; what the text has left is the card less these.
  static const double _footerHeight = 46;
  static const double _textTop = 12;
  static const double _textGap = 10;
  static const double _padding = 16;

  static const double _titleSize = 19;
  static const double _titleMinSize = 16;
  static const int _titleLines = 3;

  static const double _summarySize = 14;
  static const double _summaryMinSize = 12.5;
  static const double _summaryHeight = 1.45;

  /// What a long summary is given, in the order it is tried: the photo gives
  /// way first, down to [_photoFloor], so the text stays as large as it can;
  /// only then does the text step down, to [_summaryMinSize], and past that
  /// it ends in an ellipsis rather than fading out mid-sentence.
  static const double _photoStep = 30;
  static const double _photoFloor = 150;

  static TextStyle _titleStyle(double size) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: FontWeight.w700,
    color: _ink,
    height: 1.22,
    letterSpacing: -0.3,
  );

  static TextStyle _summaryStyle(double size) =>
      GoogleFonts.inter(fontSize: size, color: _body, height: _summaryHeight);

  static TextPainter _painter(
    String text,
    TextStyle style,
    TextScaler scaler,
    double width, {
    int? maxLines,
  }) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: maxLines,
  )..layout(maxWidth: width);

  /// The headline's size: [_titleSize], stepping down to [_titleMinSize] only
  /// for a headline that will not fit [_titleLines] lines at it (Telugu and
  /// Odia headlines, set wider than Latin ones, are the usual).
  static double _fitTitle(String title, TextScaler scaler, double width) {
    var size = _titleSize;
    while (size > _titleMinSize) {
      final painter = _painter(
        title,
        _titleStyle(size),
        scaler,
        width,
        maxLines: _titleLines,
      );
      final exceeds = painter.didExceedMaxLines;
      painter.dispose();
      if (!exceeds) break;
      size -= 0.5;
    }
    return size;
  }

  /// How tall [text] is, whole, at [size] in [width].
  static double _summaryExtent(
    String text,
    double size,
    TextScaler scaler,
    double width,
  ) {
    final painter = _painter(text, _summaryStyle(size), scaler, width);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// The photo height and summary size to set [summary] whole, given the
  /// [titleHeight] above it: the first of the options that holds it, or the
  /// last (smallest text, least photo) for one that holds none.
  static ({double photo, double size}) _plan(
    String summary,
    double titleHeight,
    TextScaler scaler,
    double width,
  ) {
    final chrome = _footerHeight + _textTop + titleHeight + _textGap;
    var option = (photo: _photoHeight, size: _summarySize);
    if (summary.isEmpty) return option;
    for (var photo = _photoHeight; photo >= _photoFloor; photo -= _photoStep) {
      option = (photo: photo, size: _summarySize);
      final room = size.height - photo - chrome;
      if (_summaryExtent(summary, _summarySize, scaler, width) <= room) {
        return option;
      }
    }
    for (var s = _summarySize - 0.5; s >= _summaryMinSize; s -= 0.5) {
      option = (photo: _photoFloor, size: s);
      final room = size.height - _photoFloor - chrome;
      if (_summaryExtent(summary, s, scaler, width) <= room) return option;
    }
    return option;
  }

  @override
  Widget build(BuildContext context) {
    final summary = article.summary.trim() == article.title.trim()
        ? ''
        : article.summary.trim();
    final date = article.publishedAt ?? article.eventDate;
    final scaler = MediaQuery.textScalerOf(context);
    final textWidth = size.width - 2 * _padding;
    final titleSize = _fitTitle(article.title, scaler, textWidth);
    final titlePainter = _painter(
      article.title,
      _titleStyle(titleSize),
      scaler,
      textWidth,
      maxLines: _titleLines,
    );
    final titleHeight = titlePainter.height;
    titlePainter.dispose();
    final plan = _plan(summary, titleHeight, scaler, textWidth);
    return SizedBox.fromSize(
      size: size,
      child: ColoredBox(
        color: _background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: plan.photo,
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
                padding: const EdgeInsets.fromLTRB(
                  _padding,
                  _textTop,
                  _padding,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.title,
                      maxLines: _titleLines,
                      overflow: TextOverflow.ellipsis,
                      style: _titleStyle(titleSize),
                    ),
                    const SizedBox(height: _textGap),
                    if (summary.isNotEmpty)
                      Expanded(
                        child: _FittedSummary(
                          text: summary,
                          size: plan.size,
                          scaler: scaler,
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
                      englishDate('d MMM y').format(date.toLocal()),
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

/// The summary at [size], or a size down from it if the room the card really
/// has is less than was planned for, and cut with an ellipsis, at the last
/// line that fits, only if it will not fit whole at the smallest size either.
class _FittedSummary extends StatelessWidget {
  final String text;
  final double size;
  final TextScaler scaler;

  const _FittedSummary({
    required this.text,
    required this.size,
    required this.scaler,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final room = constraints.maxHeight;
      var fitted = size;
      while (fitted > ShareCard._summaryMinSize &&
          ShareCard._summaryExtent(text, fitted, scaler, constraints.maxWidth) >
              room) {
        fitted -= 0.5;
      }
      // Lines counted as they are really set, not from the nominal line
      // height: the fonts that draw Hindi, Telugu and Odia are taller than
      // Inter, and a count from the nominal would run past the room.
      final painter = ShareCard._painter(
        text,
        ShareCard._summaryStyle(fitted),
        scaler,
        constraints.maxWidth,
      );
      var lines = 0;
      var used = 0.0;
      for (final line in painter.computeLineMetrics()) {
        if (used + line.height > room) break;
        used += line.height;
        lines++;
      }
      final whole = lines == painter.computeLineMetrics().length;
      painter.dispose();
      // Not even one line fits: better none than a clipped one.
      if (lines < 1) return const SizedBox.shrink();
      return Text(
        text,
        maxLines: whole ? null : lines,
        overflow: whole ? TextOverflow.clip : TextOverflow.ellipsis,
        style: ShareCard._summaryStyle(fitted),
      );
    },
  );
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
