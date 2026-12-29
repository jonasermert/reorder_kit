import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'render_reorderable_wrap.dart';
import 'reorderable_layout.dart';

/// A [Wrap] whose children can be reordered by drag and drop.
///
/// Every child needs a unique [Widget.key]. Children keep their [State] while
/// they are dragged and after they are dropped.
///
/// ```dart
/// ReorderableWrap(
///   spacing: 8,
///   runSpacing: 8,
///   onReorder: (oldIndex, newIndex) {
///     setState(() => tags.insert(newIndex, tags.removeAt(oldIndex)));
///   },
///   children: [for (final tag in tags) Chip(key: ValueKey(tag), label: Text(tag))],
/// )
/// ```
///
/// Requires an [Overlay] ancestor, which every `MaterialApp`, `CupertinoApp`
/// and [WidgetsApp] with a navigator provides.
class ReorderableWrap extends ReorderableLayout {
  /// Creates a wrap with reorderable children.
  const ReorderableWrap({
    super.key,
    required super.onReorder,
    required super.children,
    super.onReorderStarted,
    super.onNoReorder,
    super.enabled,
    super.canReorder,
    super.needsLongPress,
    super.useDragHandles,
    super.feedbackBuilder,
    super.placeholderBuilder,
    super.animationDuration,
    super.animationCurve,
    this.direction = Axis.horizontal,
    this.alignment = WrapAlignment.start,
    this.spacing = 0,
    this.runAlignment = WrapAlignment.start,
    this.runSpacing = 0,
    this.crossAxisAlignment = WrapCrossAlignment.start,
    this.textDirection,
    this.verticalDirection = VerticalDirection.down,
    this.clipBehavior = Clip.none,
  });

  /// See [Wrap.direction].
  final Axis direction;

  /// See [Wrap.alignment].
  final WrapAlignment alignment;

  /// See [Wrap.spacing].
  final double spacing;

  /// See [Wrap.runAlignment].
  final WrapAlignment runAlignment;

  /// See [Wrap.runSpacing].
  final double runSpacing;

  /// See [Wrap.crossAxisAlignment].
  final WrapCrossAlignment crossAxisAlignment;

  /// See [Wrap.textDirection].
  final TextDirection? textDirection;

  /// See [Wrap.verticalDirection].
  final VerticalDirection verticalDirection;

  /// See [Wrap.clipBehavior].
  final Clip clipBehavior;

  @internal
  @override
  Widget buildLayout(
    BuildContext context,
    Key key,
    AnimationController animation,
    List<Widget> items,
  ) => _AnimatedWrap(
    key: key,
    animation: animation,
    curve: animationCurve,
    direction: direction,
    alignment: alignment,
    spacing: spacing,
    runAlignment: runAlignment,
    runSpacing: runSpacing,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection ?? Directionality.maybeOf(context),
    verticalDirection: verticalDirection,
    clipBehavior: clipBehavior,
    children: items,
  );
}

class _AnimatedWrap extends Wrap {
  const _AnimatedWrap({
    super.key,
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
    super.children,
  });

  final AnimationController animation;
  final Curve curve;

  @override
  RenderWrap createRenderObject(BuildContext context) => RenderReorderableWrap(
    animation: animation,
    curve: curve,
    direction: direction,
    alignment: alignment,
    spacing: spacing,
    runAlignment: runAlignment,
    runSpacing: runSpacing,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection,
    verticalDirection: verticalDirection,
    clipBehavior: clipBehavior,
  );

  @override
  void updateRenderObject(BuildContext context, RenderReorderableWrap renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.curve = curve;
  }
}
