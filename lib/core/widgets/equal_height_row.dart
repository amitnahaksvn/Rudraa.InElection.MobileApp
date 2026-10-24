import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A [Row] whose children are all as tall as the tallest, which is what
/// `IntrinsicHeight(child: Row(crossAxisAlignment: stretch, ...))` is used
/// for, without its fault.
///
/// Children given an [Expanded] share the width left by the others, which take
/// their natural width (a divider, a gap, a rail); every child is as tall as
/// the tallest of the [Expanded] ones. The others do not size the row, and are
/// given its height exactly, so they may stretch to it (a rail with an
/// [Expanded] line in it).
///
/// A row's intrinsic height takes wrapping text to have more width than it will
/// be given, so a card whose text wraps to an extra line, as Hindi, Telugu and
/// Odia text does, came out short and overflowed at the bottom. Here each
/// child is laid out at the width it really gets, to find how tall it is, and
/// again at no less than the tallest's height.
///
/// The second pass gives a minimum height, not a tight one. A child given
/// tight constraints is a relayout boundary: when its text changes height after
/// the first frame (the font for Telugu or Odia arriving, a text size changed)
/// only the child is laid out again, at the height it had, and the row is
/// never told to measure again.
class EqualHeightRow extends MultiChildRenderObjectWidget {
  const EqualHeightRow({super.key, super.children});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEqualHeightRow();
}

class _RenderEqualHeightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FlexParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FlexParentData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! FlexParentData) {
      child.parentData = FlexParentData();
    }
  }

  Iterable<RenderBox> get _children sync* {
    var child = firstChild;
    while (child != null) {
      yield child;
      child = childAfter(child);
    }
  }

  static int _flexOf(RenderBox child) =>
      (child.parentData! as FlexParentData).flex ?? 0;

  /// The width each child gets in [maxWidth]: the inflexible ones their
  /// natural width, the rest sharing what is left by their flex.
  Map<RenderBox, double> _widths(double maxWidth) {
    final widths = <RenderBox, double>{};
    var used = 0.0;
    var totalFlex = 0;
    for (final child in _children) {
      final flex = _flexOf(child);
      if (flex > 0) {
        totalFlex += flex;
      } else {
        final w = child.getMaxIntrinsicWidth(double.infinity);
        widths[child] = w;
        used += w;
      }
    }
    final room = math.max(0.0, maxWidth - used);
    for (final child in _children) {
      final flex = _flexOf(child);
      if (flex > 0) widths[child] = room * flex / totalFlex;
    }
    return widths;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    final widths = _widths(width);
    return _children.fold(0.0, (tallest, child) {
      final h = child.getMaxIntrinsicHeight(widths[child]!);
      return h.isFinite ? math.max(tallest, h) : tallest;
    });
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _children.fold(0.0, (sum, c) => sum + c.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _children.fold(0.0, (sum, c) => sum + c.getMaxIntrinsicWidth(height));

  /// The height of the tallest flexible child at its width, laid out for real.
  double _tallest(Map<RenderBox, double> widths) {
    var height = 0.0;
    for (final child in _children) {
      if (_flexOf(child) == 0) continue;
      final w = widths[child]!;
      child.layout(
        BoxConstraints(minWidth: w, maxWidth: w),
        parentUsesSize: true,
      );
      height = math.max(height, child.size.height);
    }
    return height;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final widths = _widths(constraints.maxWidth);
    var height = 0.0;
    for (final child in _children) {
      if (_flexOf(child) == 0) continue;
      final w = widths[child]!;
      height = math.max(
        height,
        child.getDryLayout(BoxConstraints(minWidth: w, maxWidth: w)).height,
      );
    }
    return constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  void performLayout() {
    final widths = _widths(constraints.maxWidth);
    final height = _tallest(widths);
    var x = 0.0;
    for (final child in _children) {
      final w = widths[child]!;
      // The flexible children get no less than the height; the rest exactly
      // it, which is what lets a rail's own Expanded line fill it.
      child.layout(
        _flexOf(child) > 0
            ? BoxConstraints(minWidth: w, maxWidth: w, minHeight: height)
            : BoxConstraints.tightFor(width: w, height: height),
        parentUsesSize: true,
      );
      (child.parentData! as FlexParentData).offset = Offset(x, 0);
      x += w;
    }
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
