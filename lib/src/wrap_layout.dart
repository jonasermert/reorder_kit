import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// The layout inputs of a [RenderWrap], without its children.
///
/// [layout] predicts where a wrap would place children of given sizes. It is
/// used to evaluate every possible drop position without a real layout pass,
/// so the chosen position depends on the pointer alone and cannot oscillate.
@immutable
class WrapGeometry {
  const WrapGeometry({
    required this.constraints,
    this.direction = Axis.horizontal,
    this.alignment = WrapAlignment.start,
    this.spacing = 0,
    this.runAlignment = WrapAlignment.start,
    this.runSpacing = 0,
    this.crossAxisAlignment = WrapCrossAlignment.start,
    this.textDirection = TextDirection.ltr,
    this.verticalDirection = VerticalDirection.down,
  });

  final BoxConstraints constraints;
  final Axis direction;
  final WrapAlignment alignment;
  final double spacing;
  final WrapAlignment runAlignment;
  final double runSpacing;
  final WrapCrossAlignment crossAxisAlignment;
  final TextDirection textDirection;
  final VerticalDirection verticalDirection;

  /// Returns the top-left offset of each child, in the order of [sizes].
  List<Offset> layout(List<Size> sizes) {
    if (sizes.isEmpty) return const [];
    final horizontal = direction == Axis.horizontal;
    double mainOf(Size s) => horizontal ? s.width : s.height;
    double crossOf(Size s) => horizontal ? s.height : s.width;

    final limit = horizontal ? constraints.maxWidth : constraints.maxHeight;
    final runs = <_Run>[];
    for (var i = 0; i < sizes.length; i++) {
      final main = mainOf(sizes[i]);
      if (runs.isEmpty || runs.last.main + spacing + main - limit > precisionErrorTolerance) {
        runs.add(_Run(i, main, crossOf(sizes[i])));
      } else {
        final run = runs.last;
        run.count++;
        run.main += spacing + main;
        run.cross = math.max(run.cross, crossOf(sizes[i]));
      }
    }

    final contentMain = runs.map((r) => r.main).reduce(math.max);
    final contentCross = runs.fold(0.0, (sum, r) => sum + r.cross) + runSpacing * (runs.length - 1);
    final container = constraints.constrain(
      horizontal ? Size(contentMain, contentCross) : Size(contentCross, contentMain),
    );
    final containerMain = mainOf(container);
    final containerCross = crossOf(container);
    final rtl = textDirection == TextDirection.rtl;
    final up = verticalDirection == VerticalDirection.up;
    final flipMain = horizontal ? rtl : up;
    final flipCross = horizontal ? up : rtl;

    // Positions are computed as if nothing were flipped, then mirrored.
    final offsets = List<Offset>.filled(sizes.length, Offset.zero);
    final (runLead, runBetween) = _distribute(
      runAlignment,
      math.max(0, containerCross - contentCross),
      runSpacing,
      runs.length,
    );
    var runStart = runLead;
    for (final run in runs) {
      final (lead, between) = _distribute(
        alignment,
        math.max(0, containerMain - run.main),
        spacing,
        run.count,
      );
      var mainStart = lead;
      for (var i = run.first; i < run.first + run.count; i++) {
        final main = mainOf(sizes[i]);
        final cross = crossOf(sizes[i]);
        final crossStart =
            runStart +
            (run.cross - cross) *
                switch (crossAxisAlignment) {
                  WrapCrossAlignment.start => 0.0,
                  WrapCrossAlignment.center => 0.5,
                  WrapCrossAlignment.end => 1.0,
                };
        final m = flipMain ? containerMain - mainStart - main : mainStart;
        final c = flipCross ? containerCross - crossStart - cross : crossStart;
        offsets[i] = horizontal ? Offset(m, c) : Offset(c, m);
        mainStart += main + between;
      }
      runStart += run.cross + runBetween;
    }
    return offsets;
  }

  static (double lead, double between) _distribute(
    WrapAlignment alignment,
    double free,
    double spacing,
    int count,
  ) => switch (alignment) {
    WrapAlignment.start => (0, spacing),
    WrapAlignment.end => (free, spacing),
    WrapAlignment.center => (free / 2, spacing),
    WrapAlignment.spaceBetween when count < 2 => (0, spacing),
    WrapAlignment.spaceBetween => (0, free / (count - 1) + spacing),
    WrapAlignment.spaceAround => (free / count / 2, free / count + spacing),
    WrapAlignment.spaceEvenly => (free / (count + 1), free / (count + 1) + spacing),
  };
}

class _Run {
  _Run(this.first, this.main, this.cross);

  final int first;
  int count = 1;
  double main;
  double cross;
}
