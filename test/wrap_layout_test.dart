import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reorder_kit/src/wrap_layout.dart';

void main() {
  testWidgets('predicts the same positions as Wrap', (tester) async {
    final random = Random(1);
    T pick<T>(List<T> values) => values[random.nextInt(values.length)];

    for (var round = 0; round < 300; round++) {
      final sizes = [
        for (var i = 0; i < 1 + random.nextInt(12); i++)
          Size(10.0 + random.nextInt(120), 10.0 + random.nextInt(60)),
      ];
      final direction = pick(Axis.values);
      final alignment = pick(WrapAlignment.values);
      final runAlignment = pick(WrapAlignment.values);
      final cross = pick(WrapCrossAlignment.values);
      final text = pick(TextDirection.values);
      final vertical = pick(VerticalDirection.values);
      final spacing = random.nextInt(12).toDouble();
      final runSpacing = random.nextInt(12).toDouble();
      // Tight constraints leave free space for the alignments to distribute.
      const box = BoxConstraints.tightFor(width: 300, height: 1500);
      final constraints = pick([box, box.loosen()]);

      await tester.pumpWidget(
        Align(
          alignment: Alignment.topLeft,
          child: UnconstrainedBox(
            alignment: Alignment.topLeft,
            textDirection: TextDirection.ltr,
            clipBehavior: Clip.none,
            child: ConstrainedBox(
              constraints: constraints,
              child: Wrap(
                direction: direction,
                alignment: alignment,
                runAlignment: runAlignment,
                crossAxisAlignment: cross,
                textDirection: text,
                verticalDirection: vertical,
                spacing: spacing,
                runSpacing: runSpacing,
                children: [for (final size in sizes) SizedBox.fromSize(size: size)],
              ),
            ),
          ),
        ),
      );
      tester.takeException(); // Overflow of the test box is irrelevant here.

      final actual = tester.renderObject<RenderWrap>(find.byType(Wrap)).getChildrenAsList();
      final predicted = WrapGeometry(
        constraints: constraints,
        direction: direction,
        alignment: alignment,
        runAlignment: runAlignment,
        crossAxisAlignment: cross,
        textDirection: text,
        verticalDirection: vertical,
        spacing: spacing,
        runSpacing: runSpacing,
      ).layout(sizes);
      for (var i = 0; i < sizes.length; i++) {
        final offset = (actual[i].parentData! as WrapParentData).offset;
        expect((predicted[i] - offset).distance, lessThan(0.001), reason: 'round $round, child $i');
      }
    }
  });
}
