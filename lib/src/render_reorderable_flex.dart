import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'reorderable_render_mixin.dart';

/// A [RenderFlex] with animated, predictable reordering.
class RenderReorderableFlex extends RenderFlex with ReorderableRenderMixin<FlexParentData> {
  RenderReorderableFlex({
    required this.animation,
    required this.curve,
    super.direction,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.clipBehavior,
    super.spacing,
  });

  @override
  final AnimationController animation;

  @override
  Curve curve;

  /// Reordering changes neither the sizes of the children nor their total, so
  /// the space before, between and after them stays the same. Only the order
  /// in which their extents are added up differs.
  @override
  List<Offset> predictOffsets(List<int> order) {
    final rects = childRects;
    if (rects.isEmpty) return const [];
    final horizontal = direction == Axis.horizontal;
    final reversed = horizontal
        ? textDirection == TextDirection.rtl
        : verticalDirection == VerticalDirection.up;
    double startOf(Rect rect) => horizontal ? rect.left : rect.top;
    double extentOf(Rect rect) => horizontal ? rect.width : rect.height;

    // From here on, "visual" means left to right or top to bottom.
    final visual = reversed ? rects.reversed.toList() : rects;
    final between = visual.length < 2
        ? 0.0
        : startOf(visual[1]) - startOf(visual[0]) - extentOf(visual[0]);
    var start = startOf(visual.first);
    final result = List<Offset>.filled(order.length, Offset.zero);
    for (var i = 0; i < order.length; i++) {
      final position = reversed ? order.length - 1 - i : i;
      final rect = rects[order[position]];
      result[position] = horizontal ? Offset(start, rect.top) : Offset(rect.left, start);
      start += extentOf(rect) + between;
    }
    return result;
  }
}
