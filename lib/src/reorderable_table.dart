import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'render_reorderable_table.dart';
import 'reorderable_layout.dart';

/// A [Table] whose rows can be reordered by drag and drop.
///
/// Every [TableRow] needs a unique [TableRow.key], and all rows need the same
/// number of cells. Cells keep their [State] while their row is dragged and
/// after it is dropped. Columns keep their width during a drag.
///
/// To keep a header row in place, pin it with [canReorder]:
///
/// ```dart
/// ReorderableTable(
///   canReorder: (index) => index != 0,
///   onReorder: (oldIndex, newIndex) {
///     // The header is row 0, so the items start at row 1.
///     setState(() => items.insert(newIndex - 1, items.removeAt(oldIndex - 1)));
///   },
///   children: [
///     const TableRow(key: ValueKey('header'), children: [Text('Name'), Text('Price')]),
///     for (final item in items)
///       TableRow(key: ValueKey(item.id), children: [Text(item.name), Text(item.price)]),
///   ],
/// )
/// ```
///
/// The [border] belongs to the table, so the dragged row is shown without it.
/// Use [feedbackBuilder] to decorate that row.
///
/// Requires an [Overlay] ancestor, like `ReorderableWrap`.
class ReorderableTable extends StatelessWidget {
  /// Creates a table with reorderable rows.
  const ReorderableTable({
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
    this.columnWidths,
    this.defaultColumnWidth = const FlexColumnWidth(),
    this.textDirection,
    this.border,
    this.defaultVerticalAlignment = TableCellVerticalAlignment.top,
    this.textBaseline,
  }) : assert(
         defaultVerticalAlignment != TableCellVerticalAlignment.baseline || textBaseline != null,
         'textBaseline is required if you specify the defaultVerticalAlignment with baseline.',
       );

  /// The rows. Each needs a unique key.
  final List<TableRow> children;

  /// See [ReorderableLayout.onReorder].
  final ReorderCallback onReorder;

  /// See [ReorderableLayout.onReorderStarted].
  final ValueChanged<int>? onReorderStarted;

  /// See [ReorderableLayout.onNoReorder].
  final ValueChanged<int>? onNoReorder;

  /// See [ReorderableLayout.enabled].
  final bool enabled;

  /// See [ReorderableLayout.canReorder].
  final bool Function(int index)? canReorder;

  /// See [ReorderableLayout.needsLongPress].
  final bool needsLongPress;

  /// See [ReorderableLayout.useDragHandles].
  final bool useDragHandles;

  /// See [ReorderableLayout.feedbackBuilder].
  final ReorderFeedbackBuilder? feedbackBuilder;

  /// See [ReorderableLayout.placeholderBuilder].
  final ReorderPlaceholderBuilder? placeholderBuilder;

  /// See [ReorderableLayout.animationDuration].
  final Duration animationDuration;

  /// See [ReorderableLayout.animationCurve].
  final Curve animationCurve;

  /// See [Table.columnWidths].
  final Map<int, TableColumnWidth>? columnWidths;

  /// See [Table.defaultColumnWidth].
  final TableColumnWidth defaultColumnWidth;

  /// See [Table.textDirection].
  final TextDirection? textDirection;

  /// See [Table.border].
  final TableBorder? border;

  /// See [Table.defaultVerticalAlignment].
  final TableCellVerticalAlignment defaultVerticalAlignment;

  /// See [Table.textBaseline].
  final TextBaseline? textBaseline;

  bool _debugCheckRows() {
    final keys = <Key>{};
    for (final row in children) {
      if (row.key == null) {
        throw FlutterError('Every row of ReorderableTable must have a key, but $row has none.');
      }
      if (!keys.add(row.key!)) {
        throw FlutterError(
          'Rows of ReorderableTable must have unique keys, but ${row.key} is used twice.',
        );
      }
      if (row.children.length != children.first.children.length) {
        throw FlutterError('Every row of ReorderableTable must have the same number of cells.');
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    assert(_debugCheckRows());
    final direction = textDirection ?? Directionality.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.table,
      child: _TableLayout(
        onReorder: onReorder,
        onReorderStarted: onReorderStarted,
        onNoReorder: onNoReorder,
        enabled: enabled,
        canReorder: canReorder,
        needsLongPress: needsLongPress,
        useDragHandles: useDragHandles,
        feedbackBuilder: feedbackBuilder,
        placeholderBuilder: placeholderBuilder,
        animationDuration: animationDuration,
        animationCurve: animationCurve,
        columnCount: children.isEmpty ? 0 : children.first.children.length,
        columnWidths: columnWidths ?? const {},
        defaultColumnWidth: defaultColumnWidth,
        textDirection: direction,
        border: border,
        children: [
          for (final row in children)
            DecoratedBox(
              key: row.key,
              decoration: row.decoration ?? const BoxDecoration(),
              child: _RowCells(
                textDirection: direction,
                defaultVerticalAlignment: defaultVerticalAlignment,
                textBaseline: textBaseline,
                children: [for (final cell in row.children) _withCellRole(cell)],
              ),
            ),
        ],
      ),
    );
  }

  /// Rows may only contain cells and headers in the semantics tree.
  static Widget _withCellRole(Widget cell) => switch (cell) {
    TableCell() => cell,
    Semantics(properties: SemanticsProperties(role: SemanticsRole.cell)) => cell,
    Semantics(properties: SemanticsProperties(role: SemanticsRole.columnHeader)) => cell,
    _ => Semantics(key: cell.key, role: SemanticsRole.cell, child: cell),
  };
}

class _TableLayout extends ReorderableLayout {
  const _TableLayout({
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
    required this.columnCount,
    required this.columnWidths,
    required this.defaultColumnWidth,
    required this.textDirection,
    required this.border,
  });

  final int columnCount;
  final Map<int, TableColumnWidth> columnWidths;
  final TableColumnWidth defaultColumnWidth;
  final TextDirection textDirection;
  final TableBorder? border;

  /// Rows only allow cells as children.
  @override
  bool get excludeDraggedSemantics => true;

  @override
  (Widget, Widget Function(Key, Widget)?) unwrapChild(Widget child) => (
    child,
    (key, item) => Semantics(
      key: key,
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.row,
      child: item,
    ),
  );

  @override
  Widget buildLayout(
    BuildContext context,
    Key key,
    AnimationController animation,
    List<Widget> items,
  ) => _RowTable(
    key: key,
    animation: animation,
    curve: animationCurve,
    columnCount: columnCount,
    columnWidths: columnWidths,
    defaultColumnWidth: defaultColumnWidth,
    textDirection: textDirection,
    border: border,
    children: items,
  );
}

class _RowTable extends MultiChildRenderObjectWidget {
  const _RowTable({
    super.key,
    required this.animation,
    required this.curve,
    required this.columnCount,
    required this.columnWidths,
    required this.defaultColumnWidth,
    required this.textDirection,
    required this.border,
    required super.children,
  });

  final AnimationController animation;
  final Curve curve;
  final int columnCount;
  final Map<int, TableColumnWidth> columnWidths;
  final TableColumnWidth defaultColumnWidth;
  final TextDirection textDirection;
  final TableBorder? border;

  @override
  RenderReorderableTable createRenderObject(BuildContext context) => RenderReorderableTable(
    animation: animation,
    curve: curve,
    columnCount: columnCount,
    columnWidths: columnWidths,
    defaultColumnWidth: defaultColumnWidth,
    textDirection: textDirection,
    border: border,
  );

  @override
  void updateRenderObject(BuildContext context, RenderReorderableTable renderObject) {
    renderObject
      ..curve = curve
      ..columnCount = columnCount
      ..columnWidths = columnWidths
      ..defaultColumnWidth = defaultColumnWidth
      ..textDirection = textDirection
      ..border = border;
  }
}

class _RowCells extends MultiChildRenderObjectWidget {
  const _RowCells({
    required this.textDirection,
    required this.defaultVerticalAlignment,
    required this.textBaseline,
    required super.children,
  });

  final TextDirection textDirection;
  final TableCellVerticalAlignment defaultVerticalAlignment;
  final TextBaseline? textBaseline;

  @override
  RenderTableRowCells createRenderObject(BuildContext context) => RenderTableRowCells(
    textDirection: textDirection,
    defaultVerticalAlignment: defaultVerticalAlignment,
    textBaseline: textBaseline,
  );

  @override
  void updateRenderObject(BuildContext context, RenderTableRowCells renderObject) {
    renderObject
      ..textDirection = textDirection
      ..defaultVerticalAlignment = defaultVerticalAlignment
      ..textBaseline = textBaseline;
  }
}
