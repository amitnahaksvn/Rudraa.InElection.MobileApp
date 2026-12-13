import 'package:flutter/material.dart';

import 'loading_photo.dart';

/// Opens [imageUrl] full-screen over the current page.
void showFullScreenImage(
  BuildContext context,
  String imageUrl, {
  String? previewUrl,
  String? caption,
}) {
  Navigator.of(context).push(
    PageRouteBuilder(
      // Tells the app shell to put the bottom menu away while the photo has
      // the screen.
      fullscreenDialog: true,
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, animation, _) => FadeTransition(
        opacity: animation,
        child: FullScreenImageViewer(
          imageUrl: imageUrl,
          previewUrl: previewUrl,
          caption: caption,
        ),
      ),
      transitionDuration: const Duration(milliseconds: 180),
    ),
  );
}

/// Full-screen photo view: pinch/double-tap to zoom, drag down to dismiss.
///
/// Always dark regardless of app theme — a photo reads best on black, and the
/// viewer covers the whole screen so it isn't sitting next to themed chrome.
class FullScreenImageViewer extends StatefulWidget {
  final String imageUrl;

  /// The small copy of [imageUrl], shown blurred until it has arrived.
  final String? previewUrl;
  final String? caption;

  const FullScreenImageViewer({
    super.key,
    required this.imageUrl,
    this.previewUrl,
    this.caption,
  });

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> {
  final TransformationController _transform = TransformationController();

  /// How far the sheet has been dragged down, in logical pixels.
  double _dragOffset = 0;

  /// Drag distance that commits to a dismiss.
  static const double _dismissThreshold = 110;

  /// True once the photo is zoomed in past its fitted size. While zoomed, a
  /// vertical drag pans the photo instead of dismissing the viewer — otherwise
  /// you couldn't look at the bottom of a tall image without closing it.
  bool get _isZoomed => _transform.value.getMaxScaleOnAxis() > 1.01;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransformChanged);
  }

  void _onTransformChanged() {
    // Zooming in/out flips whether drag-to-dismiss applies, which changes
    // whether the drag handlers below are attached at all.
    setState(() {});
  }

  @override
  void dispose() {
    _transform.removeListener(_onTransformChanged);
    _transform.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    setState(() => _dragOffset = (_dragOffset + d.delta.dy).clamp(0, 600));
  }

  void _onDragEnd(DragEndDetails d) {
    final flungDown = (d.primaryVelocity ?? 0) > 700;
    if (_dragOffset > _dismissThreshold || flungDown) {
      Navigator.of(context).maybePop();
    } else {
      setState(() => _dragOffset = 0);
    }
  }

  void _toggleZoom() {
    _transform.value = _isZoomed
        ? Matrix4.identity()
        : (Matrix4.identity()..scaleByDouble(2.5, 2.5, 2.5, 1));
  }

  @override
  Widget build(BuildContext context) {
    // Fade the backdrop out as the photo is dragged away, so the gesture feels
    // like peeling the viewer off the feed rather than sliding a black box.
    final progress = (_dragOffset / _dismissThreshold).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 1 - progress * 0.55),
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              // Only intercept vertical drags while the photo is fitted;
              // once zoomed, InteractiveViewer needs them for panning.
              onVerticalDragUpdate: _isZoomed ? null : _onDragUpdate,
              onVerticalDragEnd: _isZoomed ? null : _onDragEnd,
              onDoubleTap: _toggleZoom,
              child: Transform.translate(
                offset: Offset(0, _dragOffset),
                child: InteractiveViewer(
                  transformationController: _transform,
                  minScale: 1,
                  maxScale: 5,
                  child: Center(
                    child: LoadingPhoto(
                      url: widget.imageUrl,
                      previewUrl: widget.previewUrl,
                      // No memCacheWidth: this is the one place the photo should
                      // be decoded at full resolution, since zooming in is the
                      // entire point of the screen.
                      fit: BoxFit.contain,
                      errorBuilder: (_) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 40,
                          color: Colors.white38,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Close button, on a scrim so it stays visible over a bright photo.
          Positioned(
            top: MediaQuery.of(context).padding.top + 4,
            left: 4,
            child: Opacity(
              opacity: 1 - progress,
              child: _ScrimIconButton(
                icon: Icons.close,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),

          if (widget.caption != null && widget.caption!.trim().isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Opacity(
                opacity: 1 - progress,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    MediaQuery.of(context).padding.bottom + 18,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.75),
                      ],
                    ),
                  ),
                  child: Text(
                    widget.caption!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScrimIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ScrimIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.all(8),
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 21),
      ),
    );
  }
}
