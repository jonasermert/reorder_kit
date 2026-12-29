import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reorder_kit/reorder_kit.dart';

/// A cell that counts taps, to observe whether its state survives.
class Cell extends StatefulWidget {
  const Cell(this.name, {super.key, this.size = const Size(50, 40)});

  final String name;
  final Size size;

  @override
  State<Cell> createState() => _CellState();
}

class _CellState extends State<Cell> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => taps++),
    child: SizedBox.fromSize(size: widget.size, child: Text('${widget.name}$taps')),
  );
}

Finder cell(String name) =>
    find.byWidgetPredicate((widget) => widget is Cell && widget.name == name);

Widget app(Widget child, {BoxConstraints? constraints}) => MaterialApp(
  home: Material(
    child: Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: constraints ?? const BoxConstraints(maxWidth: 400),
        child: child,
      ),
    ),
  ),
);

class Harness extends StatefulWidget {
  const Harness({super.key, this.sizes = const {}, this.header = false});

  final Map<String, Size> sizes;
  final bool header;

  @override
  State<Harness> createState() => HarnessState();
}

class HarnessState extends State<Harness> {
  final rows = ['A', 'B', 'C', 'D'];

  @override
  Widget build(BuildContext context) => app(
    ReorderableTable(
      needsLongPress: false,
      defaultColumnWidth: const IntrinsicColumnWidth(),
      border: TableBorder.all(),
      canReorder: widget.header ? (index) => index != 0 : null,
      onReorder: (from, to) => setState(() => rows.insert(to, rows.removeAt(from))),
      children: [
        for (final row in rows)
          TableRow(
            key: ValueKey(row),
            children: [
              Cell(row, size: widget.sizes[row] ?? const Size(50, 40)),
              Cell('${row}x'),
            ],
          ),
      ],
    ),
  );
}

List<String> rowsOf(WidgetTester tester) => tester.state<HarnessState>(find.byType(Harness)).rows;

Future<TestGesture> pickUp(WidgetTester tester, String name, Offset by) async {
  final gesture = await tester.startGesture(tester.getCenter(cell(name)));
  await gesture.moveBy(by / 2);
  await tester.pump();
  await gesture.moveBy(by / 2);
  await tester.pump();
  return gesture;
}

void main() {
  testWidgets('lays out like Table', (tester) async {
    final random = Random(3);
    T pick<T>(List<T> values) => values[random.nextInt(values.length)];

    for (var round = 0; round < 300; round++) {
      final rowCount = 1 + random.nextInt(4);
      final columnCount = 1 + random.nextInt(4);
      TableColumnWidth width() => pick([
        const IntrinsicColumnWidth(),
        const IntrinsicColumnWidth(flex: 2),
        const FlexColumnWidth(),
        const FlexColumnWidth(3),
        FixedColumnWidth(20.0 + random.nextInt(150)),
        const FractionColumnWidth(0.3),
        const MinColumnWidth(FixedColumnWidth(80), IntrinsicColumnWidth()),
      ]);
      final columnWidths = {
        for (var x = 0; x < columnCount; x++)
          if (random.nextBool()) x: width(),
      };
      final defaultWidth = width();
      final alignment = pick(TableCellVerticalAlignment.values);
      final direction = pick(TextDirection.values);
      final constraints = pick(const [
        BoxConstraints(maxWidth: 400),
        BoxConstraints(maxWidth: 120),
        BoxConstraints(minWidth: 350, maxWidth: 400),
        BoxConstraints.tightFor(width: 600, height: 400),
      ]);
      final rows = [
        for (var y = 0; y < rowCount; y++)
          TableRow(
            key: ValueKey(y),
            children: [
              for (var x = 0; x < columnCount; x++)
                TableCell(
                  verticalAlignment: pick([null, null, ...TableCellVerticalAlignment.values]),
                  child: Wrap(
                    key: ValueKey('$y/$x'),
                    children: [
                      for (var i = 0; i < 1 + random.nextInt(3); i++)
                        random.nextBool()
                            ? SizedBox(
                                width: 5.0 + random.nextInt(60),
                                height: 5.0 + random.nextInt(40),
                              )
                            : Text('T' * (1 + random.nextInt(3))),
                    ],
                  ),
                ),
            ],
          ),
      ];

      Future<(Size, List<Rect>)> measure(Widget table) async {
        await tester.pumpWidget(app(table, constraints: constraints));
        final origin = tester.getTopLeft(find.byWidget(table));
        return (
          tester.getSize(find.byWidget(table)),
          [
            for (var y = 0; y < rowCount; y++)
              for (var x = 0; x < columnCount; x++)
                tester.getRect(find.byKey(ValueKey('$y/$x'))).shift(-origin),
          ],
        );
      }

      final expected = await measure(
        Table(
          columnWidths: columnWidths,
          defaultColumnWidth: defaultWidth,
          defaultVerticalAlignment: alignment,
          textBaseline: TextBaseline.alphabetic,
          textDirection: direction,
          children: rows,
        ),
      );
      final actual = await measure(
        ReorderableTable(
          onReorder: (_, _) {},
          columnWidths: columnWidths,
          defaultColumnWidth: defaultWidth,
          defaultVerticalAlignment: alignment,
          textBaseline: TextBaseline.alphabetic,
          textDirection: direction,
          children: rows,
        ),
      );
      expect(actual.$1, within(distance: 0.001, from: expected.$1), reason: 'size, round $round');
      for (var i = 0; i < expected.$2.length; i++) {
        expect(
          actual.$2[i],
          rectMoreOrLessEquals(expected.$2[i], epsilon: 0.001),
          reason: 'cell $i, round $round',
        );
      }
    }
  });

  testWidgets('moves whole rows and keeps cell state', (tester) async {
    await tester.pumpWidget(const Harness(sizes: {'B': Size(50, 90)}));
    await tester.tap(cell('Ax'));
    await tester.pump();
    final gesture = await pickUp(tester, 'A', const Offset(0, 95));
    expect(find.text('Ax1'), findsOneWidget);
    // Both cells follow the pointer.
    expect(tester.getTopLeft(cell('A')).dy, 95);
    expect(tester.getTopLeft(cell('Ax')).dy, 95);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(rowsOf(tester), ['B', 'A', 'C', 'D']);
    expect(find.text('Ax1'), findsOneWidget);
    expect(tester.getTopLeft(cell('Ax')).dy, 90);
  });

  testWidgets('columns keep their width while the widest row is dragged', (tester) async {
    await tester.pumpWidget(const Harness(sizes: {'B': Size(200, 40)}));
    final gesture = await pickUp(tester, 'B', const Offset(10, 60));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(cell('Ax')).dx, 200);
    expect(tester.getTopLeft(cell('Bx')).dx, 210);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(cell('Bx')).dx, 200);
  });

  testWidgets('columns adapt when a cell changes its size', (tester) async {
    await tester.pumpWidget(const Harness());
    expect(tester.getTopLeft(cell('Ax')).dx, 50);
    await tester.pumpWidget(const Harness(sizes: {'C': Size(120, 70)}));
    expect(tester.getTopLeft(cell('Ax')).dx, 120);
    expect(tester.getTopLeft(cell('D')).dy, 150);
  });

  testWidgets('a pinned header stays in place', (tester) async {
    await tester.pumpWidget(const Harness(header: true));
    var gesture = await pickUp(tester, 'A', const Offset(0, 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(rowsOf(tester), ['A', 'B', 'C', 'D']);
    gesture = await pickUp(tester, 'C', const Offset(0, -200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(rowsOf(tester), ['A', 'C', 'B', 'D']);
  });

  testWidgets('has valid table semantics, also during a drag', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const Harness());
    final gesture = await pickUp(tester, 'A', const Offset(0, 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSemantics(find.text('A0')).getSemanticsData().role, SemanticsRole.cell);
    semantics.dispose();
  });

  testWidgets('supports intrinsic sizing', (tester) async {
    await tester.pumpWidget(
      app(
        IntrinsicWidth(
          child: IntrinsicHeight(
            child: ReorderableTable(
              onReorder: (_, _) {},
              children: const [
                TableRow(key: ValueKey(1), children: [Cell('A'), Cell('B')]),
                TableRow(key: ValueKey(2), children: [Cell('C'), Cell('D')]),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ReorderableTable)).height, 80);
  });

  testWidgets('requires keys and equally long rows', (tester) async {
    for (final rows in [
      const [
        TableRow(children: [Text('A')]),
      ],
      const [
        TableRow(key: ValueKey(1), children: [Text('A')]),
        TableRow(key: ValueKey(2), children: [Text('A'), Text('B')]),
      ],
    ]) {
      await tester.pumpWidget(app(ReorderableTable(onReorder: (_, _) {}, children: rows)));
      expect(tester.takeException(), isFlutterError);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
