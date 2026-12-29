import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Where a child was last placed, and how far from there it was drawn when the
/// order last changed.
class _Motion {
  _Motion(this.layoutOffset, this.delta);

  Offset layoutOffset;
  Offset delta;
}

/// Lets the children of a multi-child render box glide to their new place when
/// their order changes, and predicts where they would be in another order.
///
/// Layout is applied at once; only painting and hit testing are animated.
mixin ReorderableRenderMixin<P extends ContainerBoxParentData<RenderBox>>
    on
        RenderBox,
        ContainerRenderObjectMixin<RenderBox, P>,
        RenderBoxContainerDefaultsMixin<RenderBox, P> {
  AnimationController get animation;
  abstract Curve curve;

  BoxConstraints? _lastConstraints;

  /// The state of each child, in the order of the last layout.
  Map<RenderBox, _Motion> _motions = {};

  double get _remaining => animation.isAnimating ? 1 - curve.transform(animation.value) : 0;

  Offset _paintOffset(RenderBox child) =>
      (child.parentData! as P).offset + (_motions[child]?.delta ?? Offset.zero) * _remaining;

  /// The final (not animated) rectangles of all children, in child order.
  List<Rect> get childRects => [
    for (final child in getChildrenAsList()) (child.parentData! as P).offset & child.size,
  ];

  /// Returns where the children would be if they were laid out in [order].
  ///
  /// [order] lists current child indexes. The result has the same order.
  List<Offset> predictOffsets(List<int> order);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    animation.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    animation.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    final remaining = _remaining;
    super.performLayout();

    final children = getChildrenAsList();
    // Only a new order is animated. If the available space or the size of an
    // item changes, its neighbors must follow at once to not overlap.
    final resized = _lastConstraints != constraints;
    final reordered = !listEquals(children, _motions.keys.toList());
    _lastConstraints = constraints;
    var moved = false;
    final motions = <RenderBox, _Motion>{};
    for (final child in children) {
      final offset = (child.parentData! as P).offset;
      final old = _motions[child];
      final Offset delta;
      if (resized || old == null) {
        delta = Offset.zero;
      } else if (reordered) {
        delta = old.layoutOffset + old.delta * remaining - offset;
        moved = moved || delta != Offset.zero;
      } else {
        delta = old.delta;
      }
      motions[child] = _Motion(offset, delta);
    }
    _motions = motions;
    if (moved) animation.forward(from: 0);
  }

  @override
  void defaultPaint(PaintingContext context, Offset offset) {
    for (final child in getChildrenAsList()) {
      context.paintChild(child, _paintOffset(child) + offset);
    }
  }

  @override
  bool defaultHitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in getChildrenAsList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: _paintOffset(child),
        position: position,
        hitTest: (result, transformed) => child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offset = _paintOffset(child);
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }
}
