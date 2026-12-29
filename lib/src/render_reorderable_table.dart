import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'reorderable_render_mixin.dart';
import 'table_column_widths.dart';

/// Carries the column widths from the table down to the cells of a row.
///
/// Being part of the constraints, a change makes the row lay out again.
class TableRowConstraints extends BoxConstraints {
  TableRowConstraints(this.columnWidths)
    : super.tightFor(width: columnWidths.fold<double>(0, (sum, width) => sum + width));

  final List<double> columnWidths;

  @override
  bool operator ==(Object other) =>
      other is TableRowConstraints && listEquals(other.columnWidths, columnWidths);

  @override
  int get hashCode => Object.hashAll(columnWidths);
}

class TableRowParentData extends ContainerBoxParentData<RenderBox> {}

/// Compatible with [TableCell], which requires [TableCellParentData].
class RowCellParentData extends ContainerBoxParentData<RenderBox> implements TableCellParentData {
  @override
  TableCellVerticalAlignment? verticalAlignment;

  @override
  int? x;

  @override
  int? y;
}

/// Lays out the cells of a single table row.
class RenderTableRowCells extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, RowCellParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, RowCellParentData> {
  RenderTableRowCells({
    required this._textDirection,
    required this._defaultVerticalAlignment,
    required this._textBaseline,
  });

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  TableCellVerticalAlignment _defaultVerticalAlignment;
  set defaultVerticalAlignment(TableCellVerticalAlignment value) {
    if (value == _defaultVerticalAlignment) return;
    _defaultVerticalAlignment = value;
    markNeedsLayout();
  }

  TextBaseline? _textBaseline;
  set textBaseline(TextBaseline? value) {
    if (value == _textBaseline) return;
    _textBaseline = value;
    markNeedsLayout();
  }

  /// Kept for when the row is dragged and thus not laid out by its table.
  List<double> _columnWidths = const [];

  static RowCellParentData _data(RenderBox cell) => cell.parentData! as RowCellParentData;

  TableCellVerticalAlignment _alignmentOf(RenderBox cell) =>
      _data(cell).verticalAlignment ?? _defaultVerticalAlignment;

  List<double> _widthsFor(BoxConstraints constraints) =>
      constraints is TableRowConstraints ? constraints.columnWidths : _columnWidths;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! RowCellParentData) child.parentData = RowCellParentData();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _sumOverCells((cell) => cell.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sumOverCells((cell) => cell.getMaxIntrinsicWidth(double.infinity));

  double _sumOverCells(double Function(RenderBox cell) widthOf) =>
      getChildrenAsList().fold(0, (sum, cell) => sum + widthOf(cell));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final widths = _widthsFor(constraints);
    var height = 0.0;
    for (final (x, cell) in getChildrenAsList().indexed) {
      switch (_alignmentOf(cell)) {
        case TableCellVerticalAlignment.fill:
          break;
        case TableCellVerticalAlignment.baseline:
          assert(debugCannotComputeDryLayout(reason: 'Baseline alignment requires a full layout.'));
          return Size.zero;
        case _:
          height = math.max(
            height,
            cell.getDryLayout(BoxConstraints.tightFor(width: widths[x])).height,
          );
      }
    }
    return constraints.constrain(Size(constraints.minWidth, height));
  }

  @override
  void performLayout() {
    final widths = _columnWidths = _widthsFor(constraints);
    final cells = getChildrenAsList();
    assert(cells.length == widths.length);

    var height = 0.0;
    var ascent = 0.0;
    var descent = 0.0;
    final baselines = <RenderBox, double>{};
    for (final (x, cell) in cells.indexed) {
      final alignment = _alignmentOf(cell);
      if (alignment == TableCellVerticalAlignment.fill) continue;
      cell.layout(BoxConstraints.tightFor(width: widths[x]), parentUsesSize: true);
      if (alignment == TableCellVerticalAlignment.baseline) {
        final baseline = cell.getDistanceToBaseline(_textBaseline!, onlyReal: true);
        if (baseline != null) {
          baselines[cell] = baseline;
          ascent = math.max(ascent, baseline);
          descent = math.max(descent, cell.size.height - baseline);
          continue;
        }
      }
      height = math.max(height, cell.size.height);
    }
    height = math.max(height, ascent + descent);

    final rtl = _textDirection == TextDirection.rtl;
    var left = rtl ? widths.fold<double>(0, (sum, width) => sum + width) : 0.0;
    for (final (x, cell) in cells.indexed) {
      if (rtl) left -= widths[x];
      final top = switch (_alignmentOf(cell)) {
        TableCellVerticalAlignment.top => 0.0,
        TableCellVerticalAlignment.middle => (height - cell.size.height) / 2,
        TableCellVerticalAlignment.bottom => height - cell.size.height,
        // Like Table, put the top of cells without a baseline on the baseline.
        TableCellVerticalAlignment.baseline => ascent - (baselines[cell] ?? 0),
        TableCellVerticalAlignment.fill || TableCellVerticalAlignment.intrinsicHeight => 0.0,
      };
      if (_alignmentOf(cell)
          case TableCellVerticalAlignment.fill || TableCellVerticalAlignment.intrinsicHeight) {
        cell.layout(BoxConstraints.tightFor(width: widths[x], height: height));
      }
      _data(cell).offset = Offset(left, top);
      if (!rtl) left += widths[x];
    }
    size = constraints.constrain(Size(constraints.minWidth, height));
  }

  /// Makes the empty space of cells part of the row, so it can be dragged.
  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// Lays out rows below each other, with column widths shared by all rows.
///
/// Each child must lead to a [RenderTableRowCells] through boxes that pass
/// their constraints on. A child that does not, because its row is being
/// dragged, takes part in the layout with its own size.
class RenderRowTable extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, TableRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, TableRowParentData> {
  RenderRowTable({
    required this._columnCount,
    required this._columnWidths,
    required this._defaultColumnWidth,
    required this._textDirection,
    required this._border,
  });

  int _columnCount;
  set columnCount(int value) {
    if (value == _columnCount) return;
    _columnCount = value;
    markNeedsLayout();
  }

  Map<int, TableColumnWidth> _columnWidths;
  set columnWidths(Map<int, TableColumnWidth> value) {
    if (mapEquals(value, _columnWidths)) return;
    _columnWidths = value;
    markNeedsLayout();
  }

  TableColumnWidth _defaultColumnWidth;
  set defaultColumnWidth(TableColumnWidth value) {
    if (value == _defaultColumnWidth) return;
    _defaultColumnWidth = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsPaint();
  }

  TableBorder? _border;
  set border(TableBorder? value) {
    if (value == _border) return;
    _border = value;
    markNeedsPaint();
  }

  BoxConstraints? _widthsConstraints;
  List<double> _widths = const [];

  static RenderTableRowCells? _cellsOf(RenderBox row) {
    RenderObject? node = row;
    while (node != null && node is! RenderTableRowCells) {
      node = node is RenderObjectWithChildMixin ? node.child : null;
    }
    return node as RenderTableRowCells?;
  }

  List<double> _computeWidths(BoxConstraints constraints) {
    final rows = [
      for (final row in getChildrenAsList())
        if (_cellsOf(row) case final cells?) cells.getChildrenAsList(),
    ];
    // Without the dragged row the columns could get narrower, so keep them.
    final incomplete = rows.length < childCount;
    if (incomplete &&
        _widths.length == _columnCount &&
        (rows.isEmpty || _widthsConstraints == constraints)) {
      return _widths;
    }
    return computeColumnWidths(
      constraints: constraints,
      columnCount: _columnCount,
      rows: rows,
      columnWidth: (column) => _columnWidths[column] ?? _defaultColumnWidth,
    );
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! TableRowParentData) child.parentData = TableRowParentData();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth((width, cells) => width.minIntrinsicWidth(cells, double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth((width, cells) => width.maxIntrinsicWidth(cells, double.infinity));

  double _intrinsicWidth(double Function(TableColumnWidth width, List<RenderBox> cells) widthOf) {
    final rows = [
      for (final row in getChildrenAsList())
        if (_cellsOf(row) case final cells?) cells.getChildrenAsList(),
    ];
    if (rows.length < childCount) return _widths.fold(0, (sum, width) => sum + width);
    var result = 0.0;
    for (var x = 0; x < _columnCount; x++) {
      result += widthOf(_columnWidths[x] ?? _defaultColumnWidth, [for (final row in rows) row[x]]);
    }
    return result;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints.tightForFinite(width: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) => computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    if (childCount == 0) return constraints.constrain(Size.zero);
    final rowConstraints = TableRowConstraints(_computeWidths(constraints));
    var height = 0.0;
    for (final row in getChildrenAsList()) {
      height += row.getDryLayout(rowConstraints).height;
    }
    return constraints.constrain(Size(rowConstraints.maxWidth, height));
  }

  @override
  void performLayout() {
    if (childCount == 0) {
      size = constraints.constrain(Size.zero);
      return;
    }
    _widths = _computeWidths(constraints);
    _widthsConstraints = constraints;
    final rowConstraints = TableRowConstraints(_widths);
    var top = 0.0;
    for (final row in getChildrenAsList()) {
      row.layout(rowConstraints, parentUsesSize: true);
      (row.parentData! as TableRowParentData).offset = Offset(0, top);
      top += row.size.height;
    }
    size = constraints.constrain(Size(rowConstraints.maxWidth, top));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    final border = _border;
    if (border == null || childCount == 0) return;

    final rowEdges = <double>[];
    var bottom = 0.0;
    for (final row in getChildrenAsList()) {
      bottom += row.size.height;
      rowEdges.add(bottom);
    }
    final columnEdges = <double>[];
    var right = 0.0;
    for (final width in _textDirection == TextDirection.rtl ? _widths.reversed : _widths) {
      right += width;
      columnEdges.add(right);
    }
    border.paint(
      context.canvas,
      offset & Size(right, bottom),
      rows: rowEdges.take(rowEdges.length - 1),
      columns: columnEdges.take(columnEdges.length - 1),
    );
  }
}

/// A [RenderRowTable] with animated, predictable reordering.
class RenderReorderableTable extends RenderRowTable
    with ReorderableRenderMixin<TableRowParentData> {
  RenderReorderableTable({
    required this.animation,
    required this.curve,
    required super.columnCount,
    required super.columnWidths,
    required super.defaultColumnWidth,
    required super.textDirection,
    required super.border,
  });

  @override
  final AnimationController animation;

  @override
  Curve curve;

  @override
  List<Offset> predictOffsets(List<int> order) {
    final rows = getChildrenAsList();
    final result = <Offset>[];
    var top = 0.0;
    for (final index in order) {
      result.add(Offset(0, top));
      top += rows[index].size.height;
    }
    return result;
  }
}
