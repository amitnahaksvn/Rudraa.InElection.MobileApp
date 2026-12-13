import 'package:flutter/widgets.dart';

/// The rectangle a share sheet points at (iPad popover, iOS validation): the
/// widget's own box as it is drawn on screen.
///
/// `localToGlobal(zero) & size` is wrong inside a scaled canvas such as a
/// [FittedBox]: the corner is scaled but the size is not, so the rectangle can
/// run past the screen, which iOS rejects. This takes the box through its
/// whole transform, then keeps it inside the screen. Null where there is no
/// usable box, so the sheet opens without an anchor.
Rect? shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  final screen =
      View.of(context).physicalSize / View.of(context).devicePixelRatio;
  final drawn = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
  final inside = drawn.intersect(Offset.zero & screen);
  return inside.isEmpty || inside.width <= 0 || inside.height <= 0
      ? null
      : inside;
}
