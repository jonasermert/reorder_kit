import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'reorderable_render_mixin.dart';
import 'wrap_layout.dart';

/// A [RenderWrap] with animated, predictable reordering.
class RenderReorderableWrap extends RenderWrap with ReorderableRenderMixin<WrapParentData> {
  RenderReorderableWrap({
    required this.animation,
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

  @override
  final AnimationController animation;

  @override
  Curve curve;

  @override
  List<Offset> predictOffsets(List<int> order) {
    final children = getChildrenAsList();
    return WrapGeometry(
      constraints: constraints,
      direction: direction,
      alignment: alignment,
      spacing: spacing,
      runAlignment: runAlignment,
      runSpacing: runSpacing,
      crossAxisAlignment: crossAxisAlignment,
      textDirection: textDirection ?? TextDirection.ltr,
      verticalDirection: verticalDirection,
    ).layout([for (final index in order) children[index].size]);
  }
}
