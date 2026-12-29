import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Computes the column widths the way [RenderTable] does.
///
/// [rows] holds the cells of each row, all with [columnCount] cells.
List<double> computeColumnWidths({
  required BoxConstraints constraints,
  required int columnCount,
  required List<List<RenderBox>> rows,
  required TableColumnWidth Function(int column) columnWidth,
}) {
  final widths = List<double>.filled(columnCount, 0);
  final minWidths = List<double>.filled(columnCount, 0);
  final flexes = List<double?>.filled(columnCount, null);
  for (var x = 0; x < columnCount; x++) {
    final cells = [for (final row in rows) row[x]];
    final width = columnWidth(x);
    widths[x] = width.maxIntrinsicWidth(cells, constraints.maxWidth);
    minWidths[x] = width.minIntrinsicWidth(cells, constraints.maxWidth);
    flexes[x] = width.flex(cells);
  }
  double sum(Iterable<double> values) => values.fold(0, (a, b) => a + b);
  var totalFlex = sum(flexes.nonNulls);

  // Grow flexible columns into the free space, or else all columns evenly.
  final tableWidth = sum(widths);
  if (totalFlex > 0) {
    final target = constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth;
    if (tableWidth < target) {
      final fixed = sum([
        for (var x = 0; x < columnCount; x++)
          if (flexes[x] == null) widths[x],
      ]);
      for (var x = 0; x < columnCount; x++) {
        if (flexes[x] case final flex?) {
          widths[x] = math.max(widths[x], (target - fixed) * flex / totalFlex);
        }
      }
    }
  } else if (tableWidth < constraints.minWidth) {
    final extra = (constraints.minWidth - tableWidth) / columnCount;
    for (var x = 0; x < columnCount; x++) {
      widths[x] += extra;
    }
  }

  // If the table is too wide, shrink flexible columns first, then all others,
  // but none below its minimum.
  var deficit = sum(widths) - constraints.maxWidth;
  var available = columnCount;
  while (deficit > precisionErrorTolerance && totalFlex > precisionErrorTolerance) {
    var remainingFlex = 0.0;
    for (var x = 0; x < columnCount; x++) {
      final flex = flexes[x];
      if (flex == null) continue;
      final shrunk = widths[x] - deficit * flex / totalFlex;
      if (shrunk <= minWidths[x]) {
        deficit -= widths[x] - minWidths[x];
        widths[x] = minWidths[x];
        flexes[x] = null;
        available--;
      } else {
        deficit -= widths[x] - shrunk;
        widths[x] = shrunk;
        remainingFlex += flex;
      }
    }
    totalFlex = remainingFlex;
  }
  while (deficit > precisionErrorTolerance && available > 0) {
    final share = deficit / available;
    var stillShrinkable = 0;
    for (var x = 0; x < columnCount; x++) {
      final slack = widths[x] - minWidths[x];
      if (slack <= 0) continue;
      if (slack <= share) {
        deficit -= slack;
        widths[x] = minWidths[x];
      } else {
        deficit -= share;
        widths[x] -= share;
        stillShrinkable++;
      }
    }
    available = stillShrinkable;
  }
  return widths;
}
