import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'wrap_layout.dart';

class _AnimatedWrapParentData extends WrapParentData {
  /// Where layout last placed the child; null before its first layout.
  Offset? layoutOffset;

  /// Distance from [layoutOffset] to where the child was when it last moved.
  Offset delta = Offset.zero;
}

/// A [RenderWrap] whose children glide to their new place when they move.
///
/// Layout is applied at once; only painting and hit testing are animated.
class RenderReorderableWrap extends RenderWrap {
  RenderReorderableWrap({
    required this._animation,
    required this.curve,
    super.direction,
    super.alignment,
    super.spacing,
    super.runAlignment,
    super.runSpacing,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.clipBehavior,
  });

  final AnimationController _animation;
  Curve curve;
  BoxConstraints? _lastConstraints;

  double get _remaining => _animation.isAnimating ? 1 - curve.transform(_animation.value) : 0;

  static _AnimatedWrapParentData _data(RenderObject child) =>
      child.parentData! as _AnimatedWrapParentData;

  Offset _shift(RenderObject child) => _data(child).delta * _remaining;

  /// The final (not animated) rectangles of all children, in child order.
  List<Rect> get childRects => [
    for (RenderBox? child = firstChild; child != null; child = childAfter(child))
      _data(child).offset & child.size,
  ];

  WrapGeometry get geometry => WrapGeometry(
    constraints: constraints,
    direction: direction,
    alignment: alignment,
    spacing: spacing,
    runAlignment: runAlignment,
    runSpacing: runSpacing,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection ?? TextDirection.ltr,
    verticalDirection: verticalDirection,
  );

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _animation.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AnimatedWrapParentData) {
      child.parentData = _AnimatedWrapParentData();
    }
  }

  @override
  void performLayout() {
    final remaining = _remaining;
    super.performLayout();

    // A resize is not a reorder: jump instead of animating.
    final resized = _lastConstraints != constraints;
    _lastConstraints = constraints;
    var moved = false;
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      final data = _data(child);
      if (data.layoutOffset != null && data.layoutOffset != data.offset) moved = true;
    }
    if (!moved && !resized) {
      for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
        final data = _data(child);
        data.layoutOffset = data.offset;
      }
      return;
    }
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      final data = _data(child);
      final previous = data.layoutOffset;
      data.delta = resized || previous == null
          ? Offset.zero
          : previous + data.delta * remaining - data.offset;
      data.layoutOffset = data.offset;
    }
    if (!resized) _animation.forward(from: 0);
  }

  @override
  void defaultPaint(PaintingContext context, Offset offset) {
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      context.paintChild(child, _data(child).offset + _shift(child) + offset);
    }
  }

  @override
  bool defaultHitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (RenderBox? child = lastChild; child != null; child = childBefore(child)) {
      final target = child;
      final hit = result.addWithPaintOffset(
        offset: _data(child).offset + _shift(child),
        position: position,
        hitTest: (result, transformed) => target.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offset = _data(child).offset + _shift(child);
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }
}
