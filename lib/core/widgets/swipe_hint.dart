import 'dart:async';

import 'package:flutter/material.dart';

import '../storage/hint_storage.dart';

/// Which way the hint's icon moves.
enum SwipeHintDirection { up, sideways }

/// A small animated icon that says a page moves by swiping.
///
/// It sits over the page, bobbing gently in the direction to swipe, until the
/// reader swipes ([dismissOn], typically the page's controller). Then it fades
/// away and is remembered by [HintStorage] under [id], so it never shows again
/// on this device. Leaving without swiping keeps it for next time. It takes no
/// touches.
class SwipeHint extends StatefulWidget {
  /// Stored name of this hint; one per screen.
  final String id;
  final SwipeHintDirection direction;

  /// The page's controller: the hint ends once the page has moved. Its
  /// listeners also fire as the page first lays out, which is not a swipe.
  final PageController dismissOn;

  /// The icon's colour; read against the page behind it.
  final Color color;

  /// Wait before it appears, so the page has settled and is on screen.
  final Duration delay;

  const SwipeHint({
    super.key,
    required this.id,
    required this.direction,
    required this.dismissOn,
    required this.color,
    this.delay = const Duration(milliseconds: 900),
  });

  @override
  State<SwipeHint> createState() => _SwipeHintState();
}

class _SwipeHintState extends State<SwipeHint> with TickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  bool _shown = false;
  bool _gone = false;
  double? _origin;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    widget.dismissOn.addListener(_swiped);
    _start();
  }

  Future<void> _start() async {
    if (await HintStorage.seen(widget.id)) {
      _gone = true;
      return;
    }
    if (!mounted || _gone) return;
    _wait = Timer(widget.delay, _show);
  }

  void _show() {
    if (!mounted || _gone) return;
    _shown = true;
    _fade.forward();
    if (!MediaQuery.disableAnimationsOf(context)) _bob.repeat(reverse: true);
  }

  void _swiped() {
    if (_gone) return;
    final controller = widget.dismissOn;
    final page = controller.hasClients ? controller.page : null;
    if (page == null) return;
    _origin ??= page;
    if ((page - _origin!).abs() < 0.05) return;
    _gone = true;
    HintStorage.markSeen(widget.id);
    if (_shown) {
      _fade.reverse().whenComplete(() {
        if (mounted) _bob.stop();
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    widget.dismissOn.removeListener(_swiped);
    _bob.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final up = widget.direction == SwipeHintDirection.up;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: Listenable.merge([_bob, _fade]),
          builder: (context, _) {
            if (_fade.value == 0) return const SizedBox.shrink();
            final t = Curves.easeInOut.transform(_bob.value);
            // One chevron nudges onward while it breathes.
            final offset = up ? Offset(0, 4 - 10 * t) : Offset(10 * t - 4, 0);
            return Opacity(
              opacity: _fade.value * (1 - 0.55 * t),
              child: Transform.translate(
                offset: offset,
                child: Icon(
                  up
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  size: 32,
                  color: widget.color,
                  shadows: const [Shadow(blurRadius: 4, color: Colors.black26)],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
