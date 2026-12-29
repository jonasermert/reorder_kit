import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'reorderable_render_mixin.dart';

/// Decorates the item that follows the pointer.
typedef ReorderFeedbackBuilder = Widget Function(BuildContext context, int index, Widget child);

/// Builds what is shown in the gap the dragged item will drop into.
///
/// The result is forced to the size of the dragged item.
typedef ReorderPlaceholderBuilder = Widget Function(BuildContext context, int index);

/// The drag and drop behavior shared by all reorderable layouts.
///
/// Use one of its subclasses, such as `ReorderableWrap`, `ReorderableRow` or
/// `ReorderableColumn`.
abstract class ReorderableLayout extends StatefulWidget {
  /// Creates a reorderable layout.
  const ReorderableLayout({
    super.key,
    required this.onReorder,
    required this.children,
    this.onReorderStarted,
    this.onNoReorder,
    this.enabled = true,
    this.canReorder,
    this.needsLongPress = true,
    this.useDragHandles = false,
    this.feedbackBuilder,
    this.placeholderBuilder,
    this.animationDuration = const Duration(milliseconds: 200),
    this.animationCurve = Curves.easeOutCubic,
  });

  /// Called when an item is dropped at a new position.
  ///
  /// `newIndex` is the index after the item was removed, so the update is
  /// always `list.insert(newIndex, list.removeAt(oldIndex))`.
  final ReorderCallback onReorder;

  /// Called with the index of the item when a drag starts.
  final ValueChanged<int>? onReorderStarted;

  /// Called when a drag ends without changing the order.
  final ValueChanged<int>? onNoReorder;

  /// Whether items can be dragged at all.
  final bool enabled;

  /// Whether the item at an index takes part in reordering.
  ///
  /// An item for which this returns false is pinned: it cannot be dragged, and
  /// other items cannot be moved past it. Defaults to true for all items.
  final bool Function(int index)? canReorder;

  /// Whether a drag starts after a long press (true) or immediately.
  ///
  /// Has no effect on [ReorderableDragHandle], which always starts
  /// immediately.
  final bool needsLongPress;

  /// Whether items can only be dragged by a [ReorderableDragHandle].
  final bool useDragHandles;

  /// Decorates the dragged item. By default it is shown unchanged.
  final ReorderFeedbackBuilder? feedbackBuilder;

  /// Fills the gap left for the dragged item. By default the gap is empty.
  final ReorderPlaceholderBuilder? placeholderBuilder;

  /// How long items take to move. Ignored if the platform disables animations.
  final Duration animationDuration;

  /// The curve items move with.
  final Curve animationCurve;

  /// The items. Each needs a unique key.
  final List<Widget> children;

  /// Builds the widget that lays out [items].
  ///
  /// Its render object must mix in [ReorderableRenderMixin].
  @internal
  Widget buildLayout(
    BuildContext context,
    Key key,
    AnimationController animation,
    List<Widget> items,
  );

  /// Splits a child into its content and the parent data widget around it.
  ///
  /// The content moves to the overlay while it is dragged, where parent data
  /// such as that of [Expanded] does not apply.
  @internal
  (Widget content, Widget Function(Key key, Widget item)? wrapItem) unwrapChild(Widget child) =>
      (child, null);

  /// Whether an item is left out of the semantics tree while it is dragged.
  ///
  /// [OverlayPortal] adds semantics nodes of its own, which some semantics
  /// roles do not allow as children.
  @internal
  bool get excludeDraggedSemantics => false;

  @override
  State<ReorderableLayout> createState() => _ReorderableLayoutState();
}

class _ReorderableLayoutState extends State<ReorderableLayout> with TickerProviderStateMixin {
  final GlobalKey _layoutKey = GlobalKey();

  /// Lets an item move between the layout and the overlay without losing state.
  final Map<Key, GlobalKey> _contentKeys = {};

  late final AnimationController _shift = AnimationController(vsync: this);
  late final AnimationController _settle = AnimationController(vsync: this)
    ..addListener(_onSettleTick)
    ..addStatusListener((status) {
      if (status.isCompleted) _endSettle();
    });

  _DragSession? _session;

  ReorderableRenderMixin get _render =>
      _layoutKey.currentContext!.findRenderObject()! as ReorderableRenderMixin;

  bool _isMovable(int index) => widget.enabled && (widget.canReorder?.call(index) ?? true);

  int _indexOf(Key key) => widget.children.indexWhere((child) => child.key == key);

  bool _debugCheckKeys() {
    final keys = <Key>{};
    for (final child in widget.children) {
      if (child.key == null) {
        throw FlutterError(
          'Every child of ${widget.runtimeType} must have a key, but $child has none.',
        );
      }
      if (!keys.add(child.key!)) {
        throw FlutterError(
          'Children of ${widget.runtimeType} must have unique keys, but ${child.key} is used twice.',
        );
      }
    }
    return true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateDurations();
  }

  @override
  void didUpdateWidget(ReorderableLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateDurations();
    final keys = [for (final child in widget.children) child.key];
    _contentKeys.removeWhere((key, _) => !keys.contains(key));

    final session = _session;
    if (session == null) return;
    final index = _indexOf(session.key);
    final sameItems = _listEquals(keys, [for (final child in oldWidget.children) child.key]);
    // An order based on outdated items is meaningless, so give the drag up.
    if (index < 0 || (!session.settling && (!sameItems || !_isMovable(index)))) {
      _settle.stop();
      _removeSession();
    }
  }

  static bool _listEquals(List<Key?> a, List<Key?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _updateDurations() {
    final duration = MediaQuery.maybeDisableAnimationsOf(context) ?? false
        ? Duration.zero
        : widget.animationDuration;
    _shift.duration = duration;
    _settle.duration = duration;
  }

  @override
  void dispose() {
    _session?.dispose();
    _session = null;
    _shift.dispose();
    _settle.dispose();
    super.dispose();
  }

  void _removeSession() {
    final session = _session;
    _session = null;
    // The overlay still listens until the next build has removed it.
    if (session != null) {
      session.closed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => session.dispose());
    }
  }

  Drag? _startDrag(Key key, Offset pointer, {bool haptic = false}) {
    final index = _indexOf(key);
    if (!mounted || _session != null || index < 0 || !_isMovable(index)) return null;

    // Items can only move within the stretch between two pinned items.
    var first = index;
    while (first > 0 && _isMovable(first - 1)) {
      first--;
    }
    var last = index;
    while (last < widget.children.length - 1 && _isMovable(last + 1)) {
      last++;
    }

    final content = _contentKeys[key]!.currentContext!.findRenderObject()! as RenderBox;
    final origin = content.localToGlobal(Offset.zero);
    final scrollable = Scrollable.maybeOf(context);
    final session = _DragSession(
      owner: this,
      key: key,
      size: content.size,
      grabOffset: pointer - origin,
      origin: origin,
      startIndex: index,
      firstIndex: first,
      lastIndex: last,
      scroller: scrollable == null
          ? null
          : EdgeDraggingAutoScroller(
              scrollable,
              onScrollViewScrolled: _onAutoScrolled,
              velocityScalar: 50,
            ),
    );
    if (haptic) HapticFeedback.selectionClick();
    setState(() => _session = session);
    widget.onReorderStarted?.call(index);
    return session;
  }

  void _onAutoScrolled() {
    final session = _session;
    if (session == null || session.settling) return;
    _updateTarget(session);
    session.scroller?.startAutoScrollIfNecessary(session.rect);
  }

  void _moveDrag(_DragSession session, Offset pointer) {
    if (session != _session || session.settling) return;
    session.topLeft.value = pointer - session.grabOffset;
    _updateTarget(session);
    session.scroller?.startAutoScrollIfNecessary(session.rect);
  }

  /// Picks the position whose slot would end up closest to the dragged item.
  void _updateTarget(_DragSession session) {
    final render = _render;
    final center = render.globalToLocal(session.rect.center);
    if (render.childCount != widget.children.length) return;
    // Children are laid out in the current preview order. List them as if the
    // dragged one were back at its start.
    final order = List<int>.generate(render.childCount, (i) => i);
    order.insert(session.startIndex, order.removeAt(session.laidOutIndex));

    double distanceAt(int index) {
      final candidate = [...order];
      candidate.insert(index, candidate.removeAt(session.startIndex));
      final slot = render.predictOffsets(candidate)[index] & session.size;
      return (slot.center - center).distanceSquared;
    }

    var best = session.targetIndex;
    var bestDistance = distanceAt(best);
    for (var i = session.firstIndex; i <= session.lastIndex; i++) {
      final distance = distanceAt(i);
      if (distance < bestDistance - precisionErrorTolerance) {
        best = i;
        bestDistance = distance;
      }
    }
    if (best != session.targetIndex) setState(() => session.targetIndex = best);
  }

  void _drop(_DragSession session, {required bool cancelled}) {
    if (session != _session || session.settling) return;
    session.scroller?.stopAutoScroll();
    final from = session.startIndex;
    final to = cancelled ? from : session.targetIndex;
    setState(() {
      session.settling = true;
      session.settleFrom = session.topLeft.value;
    });
    // Report right away rather than after the animation, so that a drop is not
    // lost if this widget is removed in the meantime.
    if (from == to) {
      widget.onNoReorder?.call(from);
    } else {
      widget.onReorder(from, to);
    }
    if (mounted && _session == session) _settle.forward(from: 0);
  }

  void _onSettleTick() {
    final session = _session;
    final index = session == null ? -1 : _indexOf(session.key);
    if (session == null || !session.settling || index < 0) return;
    final rects = _render.childRects;
    if (index >= rects.length) return;
    // Look the slot up on every tick: it moves if the page is scrolled.
    final slot = _render.localToGlobal(rects[index].topLeft);
    session.topLeft.value = Offset.lerp(
      session.settleFrom,
      slot,
      widget.animationCurve.transform(_settle.value),
    )!;
  }

  void _endSettle() {
    if (_session?.settling ?? false) setState(_removeSession);
  }

  @override
  Widget build(BuildContext context) {
    assert(_debugCheckKeys());
    final session = _session;
    final order = List<int>.generate(widget.children.length, (i) => i);
    if (session != null && !session.settling) {
      order.insert(session.targetIndex, order.removeAt(session.startIndex));
      session.laidOutIndex = session.targetIndex;
    }
    return widget.buildLayout(context, _layoutKey, _shift, [
      for (final index in order) _buildItem(index),
    ]);
  }

  Widget _buildItem(int index) {
    final key = widget.children[index].key!;
    final (child, wrapItem) = widget.unwrapChild(widget.children[index]);
    final session = _session;
    final content = KeyedSubtree(key: _contentKeys.putIfAbsent(key, GlobalKey.new), child: child);

    final item = _ItemScope(
      key: wrapItem == null ? ValueKey(key) : null,
      startDrag: (pointer) => _startDrag(key, pointer),
      child: RawGestureDetector(
        gestures: _isMovable(index) && !widget.useDragHandles ? _itemGestures(key) : const {},
        child: session != null && session.key == key
            ? ExcludeSemantics(
                excluding: widget.excludeDraggedSemantics,
                child: OverlayPortal(
                  controller: session.portal,
                  overlayChildBuilder: (context) =>
                      _buildFeedback(context, session, index, content),
                  child: SizedBox.fromSize(
                    size: session.size,
                    child: widget.placeholderBuilder?.call(context, index),
                  ),
                ),
              )
            : content,
      ),
    );
    return wrapItem?.call(ValueKey(key), item) ?? item;
  }

  Map<Type, GestureRecognizerFactory> _itemGestures(Key key) => widget.needsLongPress
      ? {
          DelayedMultiDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<DelayedMultiDragGestureRecognizer>(
                DelayedMultiDragGestureRecognizer.new,
                (recognizer) =>
                    recognizer.onStart = (pointer) => _startDrag(key, pointer, haptic: true),
              ),
        }
      : _immediateDrag((pointer) => _startDrag(key, pointer));

  Widget _buildFeedback(BuildContext context, _DragSession session, int index, Widget content) {
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    return ValueListenableBuilder<Offset>(
      valueListenable: session.topLeft,
      builder: (context, topLeft, child) {
        final local = overlay.globalToLocal(topLeft);
        return Positioned(left: local.dx, top: local.dy, child: child!);
      },
      child: IgnorePointer(
        child: SizedBox.fromSize(
          size: session.size,
          child: widget.feedbackBuilder?.call(context, index, content) ?? content,
        ),
      ),
    );
  }
}

Map<Type, GestureRecognizerFactory> _immediateDrag(GestureMultiDragStartCallback onStart) => {
  ImmediateMultiDragGestureRecognizer:
      GestureRecognizerFactoryWithHandlers<ImmediateMultiDragGestureRecognizer>(
        ImmediateMultiDragGestureRecognizer.new,
        (recognizer) => recognizer.onStart = onStart,
      ),
};

/// One drag, from pick-up until the item has settled in its slot.
class _DragSession extends Drag {
  _DragSession({
    required this.owner,
    required this.key,
    required this.size,
    required this.grabOffset,
    required Offset origin,
    required this.startIndex,
    required this.firstIndex,
    required this.lastIndex,
    required this.scroller,
  }) : topLeft = ValueNotifier(origin),
       targetIndex = startIndex,
       laidOutIndex = startIndex;

  final _ReorderableLayoutState owner;
  final Key key;
  final Size size;
  final Offset grabOffset;
  final int startIndex;
  final int firstIndex;
  final int lastIndex;
  final EdgeDraggingAutoScroller? scroller;

  /// Global position of the dragged item.
  final ValueNotifier<Offset> topLeft;

  /// Shown before it is attached, so it appears in the frame that builds it.
  final OverlayPortalController portal = OverlayPortalController()..show();

  int targetIndex;

  /// The [targetIndex] the layout was last built with.
  int laidOutIndex;
  bool settling = false;
  Offset settleFrom = Offset.zero;
  bool closed = false;

  Rect get rect => topLeft.value & size;

  @override
  void update(DragUpdateDetails details) {
    if (!closed) owner._moveDrag(this, details.globalPosition);
  }

  @override
  void end(DragEndDetails details) {
    if (!closed) owner._drop(this, cancelled: false);
  }

  @override
  void cancel() {
    if (!closed) owner._drop(this, cancelled: true);
  }

  void dispose() {
    closed = true;
    scroller?.stopAutoScroll();
    topLeft.dispose();
  }
}

class _ItemScope extends InheritedWidget {
  const _ItemScope({super.key, required this.startDrag, required super.child});

  final GestureMultiDragStartCallback startDrag;

  @override
  bool updateShouldNotify(_ItemScope oldWidget) => false;
}

/// Starts dragging the surrounding [ReorderableLayout] item when it is dragged.
///
/// Set [ReorderableLayout.useDragHandles] to make this the only way to drag.
class ReorderableDragHandle extends StatelessWidget {
  /// Creates a drag handle.
  const ReorderableDragHandle({super.key, required this.child});

  /// The visible handle, usually an icon.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: _immediateDrag((pointer) {
          final scope = context.getInheritedWidgetOfExactType<_ItemScope>();
          assert(scope != null, 'ReorderableDragHandle must be inside a reorderable layout.');
          return scope?.startDrag(pointer);
        }),
        child: child,
      ),
    );
  }
}
