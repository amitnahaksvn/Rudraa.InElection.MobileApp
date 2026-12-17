import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// A trailer playing in the app, in YouTube's own embedded player.
///
/// YouTube allows its videos in another app only through that player, used
/// as it is: nothing laid over it, its ads left alone, at least 200 by 200
/// points, and the app named in the Referer of the player's request, as an
/// `https://` address whose host is the app's ID. A page a WebView loads from
/// a string sends no Referer of its own, and YouTube then refuses to play
/// (error 153), so the page is given the app's address as its own.
///
/// Anything the player opens beyond itself (the video on YouTube, its
/// channel, the YouTube logo, an ad's site) goes to the YouTube app or the
/// browser.
class WatchTrailer extends StatefulWidget {
  /// The video's YouTube key, eleven letters, digits, `-` or `_`.
  final String videoKey;

  const WatchTrailer({super.key, required this.videoKey});

  /// The app's ID as YouTube asks for it: the bundle ID on iOS, the Play
  /// app ID on Android.
  static String get appAddress => defaultTargetPlatform == TargetPlatform.iOS
      ? 'https://com.ampa.civix'
      : 'https://in.civix.app';

  /// The page the player sits in: YouTube's frame filling it, black around,
  /// playing at once, inline rather than in the full screen.
  static String page(String videoKey) =>
      '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
<style>
html, body { margin: 0; height: 100%; background: #000; overflow: hidden; }
iframe { position: fixed; inset: 0; width: 100%; height: 100%; border: 0; }
</style>
</head>
<body>
<iframe
  src="https://www.youtube.com/embed/$videoKey?playsinline=1&amp;autoplay=1&amp;rel=0"
  title="Trailer"
  allow="autoplay; encrypted-media; picture-in-picture; fullscreen"
  allowfullscreen
  referrerpolicy="strict-origin-when-cross-origin"></iframe>
</body>
</html>
''';

  @override
  State<WatchTrailer> createState() => _WatchTrailerState();
}

class _WatchTrailerState extends State<WatchTrailer> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    // On iOS a video plays in the full screen unless the WebView is told it
    // may play inline, and it waits for a tap unless told it need not; the
    // tap on "Watch trailer" was that tap.
    final params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    _controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(onNavigationRequest: _navigate),
      )
      ..loadHtmlString(
        WatchTrailer.page(widget.videoKey),
        baseUrl: WatchTrailer.appAddress,
      );
    if (_controller.platform case final AndroidWebViewController android) {
      android.setMediaPlaybackRequiresUserGesture(false);
    }
  }

  /// The player's own page stays, and so does all that YouTube loads in its
  /// frame; a page anything opens in place of ours goes out of the app.
  NavigationDecision _navigate(NavigationRequest request) {
    if (!request.isMainFrame) return NavigationDecision.navigate;
    final uri = Uri.tryParse(request.url);
    if (uri == null ||
        uri.scheme == 'about' ||
        uri.host == Uri.parse(WatchTrailer.appAddress).host) {
      return NavigationDecision.navigate;
    }
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) {
        // Nowhere to open it: the player stays as it was.
        return false;
      });
    }
    return NavigationDecision.prevent;
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: WebViewWidget(
      controller: _controller,
      // The player takes every touch on it at once, so its own controls
      // (the seek bar above all) answer as soon as they are dragged.
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
    ),
  );
}
