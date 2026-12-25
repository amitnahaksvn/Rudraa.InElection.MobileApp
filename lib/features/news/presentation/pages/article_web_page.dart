import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/analytics/analytics.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/civic_widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/localization/app_localizations.dart';

/// Reads the publisher's own page for an article inside the app.
///
/// A WebView rather than handing the URL to Safari, so the back button returns
/// straight to the feed with its scroll position intact instead of bouncing the
/// user out to another app and back.
class ArticleWebPage extends StatefulWidget {
  final String url;

  /// Publisher name, shown as the title until the page reports its own.
  final String source;

  final AppColorScheme colors;

  const ArticleWebPage({
    super.key,
    required this.url,
    required this.source,
    required this.colors,
  });

  @override
  State<ArticleWebPage> createState() => _ArticleWebPageState();
}

class _ArticleWebPageState extends State<ArticleWebPage> {
  late final WebViewController _controller;

  /// 0–1 load progress; the bar is hidden once it reaches 1.
  double _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          // A page that redirects to something other than a web page cannot
          // be shown here, and the WebView just stays blank. X does this to
          // every embedded browser on iOS: a tweet answers with a redirect to
          // `x-safari-https://…`, Apple's "open me in Safari" scheme. Hand
          // such a link to the system (Safari, or the X app) and leave the
          // reader, rather than strand the user on an empty page.
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null || uri.scheme == 'http' || uri.scheme == 'https') {
              return NavigationDecision.navigate;
            }
            if (uri.scheme == 'about' ||
                uri.scheme == 'data' ||
                uri.scheme == 'blob' ||
                uri.scheme == 'javascript') {
              return NavigationDecision.navigate;
            }
            if (request.isMainFrame) _handOff(uri);
            return NavigationDecision.prevent;
          },
          onProgress: (p) {
            if (mounted) setState(() => _progress = p / 100);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _progress = 1);
          },
          onWebResourceError: (e) {
            // Only surface failures of the main document. News pages pull in a
            // lot of trackers and ad slots that fail routinely; showing an error
            // screen because one of those 404'd would be wrong.
            if (e.isForMainFrame != true) return;
            if (mounted) setState(() => _error = e.description);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  /// Opens a link the WebView cannot show in whatever the system has for it,
  /// then returns to the feed. Only the article's own page, before it has
  /// loaded, is followed out of the app: an ad frame, or a loaded page asking
  /// for an app scheme, is dropped, so a page cannot bounce the reader into
  /// another app on its own.
  bool _handedOff = false;
  Future<void> _handOff(Uri uri) async {
    if (_handedOff || _progress >= 1) return;
    _handedOff = true;
    // `x-safari-https://…` is `https://…` addressed to Safari.
    final target = uri.scheme.startsWith('x-safari-')
        ? uri.replace(scheme: uri.scheme.substring('x-safari-'.length))
        : uri;
    var opened = false;
    try {
      opened = await launchUrl(target, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened) {
      // Nothing on the device takes it: try the article's own URL instead.
      final original = Uri.tryParse(widget.url);
      if (original != null) {
        try {
          opened = await launchUrl(
            original,
            mode: LaunchMode.externalApplication,
          );
        } catch (_) {}
      }
    }
    if (!mounted) return;
    if (opened) {
      Navigator.of(context).maybePop();
    } else {
      setState(() => _error = 'unsupported redirect');
    }
  }

  Future<void> _openExternally() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Returns straight to the feed.
  ///
  /// Deliberately does *not* walk the WebView's own history first. News pages
  /// redirect on load (consent walls, AMP, regional editions), so a single tap
  /// would otherwise land on an interstitial the user never chose to visit and
  /// Back would need pressing several times to escape. One tap, back to the feed.
  void _onBack() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);

    // No PopScope: the back button and the edge-swipe should both do the same
    // plain thing — leave the reader and return to the feed.
    return Scaffold(
      backgroundColor: colors.page,
      appBar: AppBar(
        backgroundColor: colors.page,
        surfaceTintColor: colors.bg,
        elevation: 0,
        leading: Center(
          child: AppBackButton(onPressed: _onBack, tooltip: tr('Back to feed')),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.source,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyMed(colors.ink, size: 14.5),
            ),
            Text(
              Uri.tryParse(widget.url)?.host ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.mono(colors.inkFaint, size: 10),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new, size: 19),
            color: colors.inkSoft,
            tooltip: tr('Open in browser'),
            onPressed: _openExternally,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: _progress >= 1
              ? const SizedBox(height: 2)
              : LinearProgressIndicator(
                  value: _progress,
                  minHeight: 2,
                  backgroundColor: colors.bg,
                  valueColor: AlwaysStoppedAnimation(colors.accent),
                ),
        ),
      ),
      body: _error != null
          ? _LoadError(colors: colors, onOpenExternally: _openExternally)
          : WebViewWidget(controller: _controller),
    );
  }
}

/// Shown when the article's own page fails to load — offers the system browser
/// as a fallback rather than leaving the user on a blank screen.
class _LoadError extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onOpenExternally;

  const _LoadError({required this.colors, required this.onOpenExternally});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 34,
              color: colors.inkFaint.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 14),
            Text(
              tr("Couldn't open this article"),
              textAlign: TextAlign.center,
              style: AppTypography.bodyMed(colors.inkSoft, size: 15),
            ),
            const SizedBox(height: 6),
            Text(
              tr("The publisher's page didn't load."),
              textAlign: TextAlign.center,
              style: AppTypography.body(colors.inkFaint, size: 13),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: onOpenExternally,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tr('Open in browser'),
                  style: AppTypography.bodyMed(colors.onAccent, size: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens [url] in the in-app reader. No-op for an empty or unparseable URL, so
/// a feed item that arrived without one simply doesn't respond to the tap.
Future<void> openArticleUrl(
  BuildContext context, {
  required String url,
  required String source,
  required AppColorScheme colors,
}) async {
  if (url.trim().isEmpty) return;
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return;
  Analytics.sourceOpen(source);

  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ArticleWebPage(url: url, source: source, colors: colors),
    ),
  );
}
