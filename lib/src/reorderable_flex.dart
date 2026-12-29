import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'render_reorderable_flex.dart';
import 'reorderable_layout.dart';

/// A [Row] whose children can be reordered by drag and drop.
///
/// Every child needs a unique [Widget.key]. Children keep their [State] while
/// they are dragged and after they are dropped. To let a child fill the free
/// space, use an [Expanded] or [Flexible] with a key directly as child.
///
/// ```dart
/// ReorderableRow(
///   onReorder: (oldIndex, newIndex) {
///     setState(() => items.insert(newIndex, items.removeAt(oldIndex)));
///   },
///   children: [for (final item in items) Text(item, key: ValueKey(item))],
/// )
/// ```
///
/// Like a [Row] it does not scroll.
/// Requires an [Overlay] ancestor, like `ReorderableWrap`.
class ReorderableRow extends _ReorderableFlex {
  /// Creates a horizontal array of reorderable children.
  const ReorderableRow({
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
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.spacing,
    super.clipBehavior,
  }) : super(direction: Axis.horizontal);
}

/// A [Column] whose children can be reordered by drag and drop.
///
/// Every child needs a unique [Widget.key]. Children keep their [State] while
/// they are dragged and after they are dropped. To let a child fill the free
/// space, use an [Expanded] or [Flexible] with a key directly as child.
///
/// ```dart
/// ReorderableColumn(
///   onReorder: (oldIndex, newIndex) {
///     setState(() => items.insert(newIndex, items.removeAt(oldIndex)));
///   },
///   children: [for (final item in items) ListTile(key: ValueKey(item), title: Text(item))],
/// )
/// ```
///
/// For long lists, prefer the lazily built `ReorderableListView`.
/// Requires an [Overlay] ancestor, like `ReorderableWrap`.
class ReorderableColumn extends _ReorderableFlex {
  /// Creates a vertical array of reorderable children.
  const ReorderableColumn({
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
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.spacing,
    super.clipBehavior,
  }) : super(direction: Axis.vertical);
}

abstract class _ReorderableFlex extends ReorderableLayout {
  const _ReorderableFlex({
    super.key,
    required this.direction,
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
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.max,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.textDirection,
    this.verticalDirection = VerticalDirection.down,
    this.spacing = 0,
    this.clipBehavior = Clip.none,
  }) : assert(
         crossAxisAlignment != CrossAxisAlignment.baseline,
         'Baseline alignment is not supported: the gap left by a dragged item has no baseline.',
       );

  /// The axis along which the children are placed.
  final Axis direction;

  /// See [Flex.mainAxisAlignment].
  final MainAxisAlignment mainAxisAlignment;

  /// See [Flex.mainAxisSize].
  final MainAxisSize mainAxisSize;

  /// See [Flex.crossAxisAlignment].
  ///
  /// [CrossAxisAlignment.baseline] is not supported.
  final CrossAxisAlignment crossAxisAlignment;

  /// See [Flex.textDirection].
  final TextDirection? textDirection;

  /// See [Flex.verticalDirection].
  final VerticalDirection verticalDirection;

  /// See [Flex.spacing].
  final double spacing;

  /// See [Flex.clipBehavior].
  final Clip clipBehavior;

  @internal
  @override
  (Widget, Widget Function(Key, Widget)?) unwrapChild(Widget child) => switch (child) {
    Flexible(:final flex, :final fit, child: final content) => (
      content,
      (key, item) => Flexible(key: key, flex: flex, fit: fit, child: item),
    ),
    _ => (child, null),
  };

  @internal
  @override
  Widget buildLayout(
    BuildContext context,
    Key key,
    AnimationController animation,
    List<Widget> items,
  ) => _AnimatedFlex(
    key: key,
    animation: animation,
    curve: animationCurve,
    direction: direction,
    mainAxisAlignment: mainAxisAlignment,
    mainAxisSize: mainAxisSize,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection ?? Directionality.maybeOf(context),
    verticalDirection: verticalDirection,
    spacing: spacing,
    clipBehavior: clipBehavior,
    children: items,
  );
}

class _AnimatedFlex extends Flex {
  const _AnimatedFlex({
    super.key,
    required this.animation,
    required this.curve,
    required super.direction,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.spacing,
    super.clipBehavior,
    super.children,
  });

  final AnimationController animation;
  final Curve curve;

  @override
  RenderFlex createRenderObject(BuildContext context) => RenderReorderableFlex(
    animation: animation,
    curve: curve,
    direction: direction,
    mainAxisAlignment: mainAxisAlignment,
    mainAxisSize: mainAxisSize,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection,
    verticalDirection: verticalDirection,
    spacing: spacing,
    clipBehavior: clipBehavior,
  );

  @override
  void updateRenderObject(BuildContext context, RenderReorderableFlex renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.curve = curve;
  }
}
