import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reorder_kit/reorder_kit.dart';
import 'package:reorder_kit/src/reorderable_render_mixin.dart';

/// A box that counts taps, to observe whether its state survives.
class Box extends StatefulWidget {
  const Box(this.name, this.size, {super.key});

  final String name;
  final Size size;

  @override
  State<Box> createState() => _BoxState();
}

class _BoxState extends State<Box> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: SizedBox.fromSize(size: widget.size, child: Text('${widget.name}$taps')),
  );
}

Widget app(Widget child, {TextDirection textDirection = TextDirection.ltr}) => MaterialApp(
  home: Directionality(
    textDirection: textDirection,
    child: Material(
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 600, height: 500, child: child),
      ),
    ),
  ),
);

Finder box(String name) => find.byWidgetPredicate((widget) => widget is Box && widget.name == name);

Future<void> drag(WidgetTester tester, String name, Offset by) async {
  final gesture = await tester.startGesture(tester.getCenter(box(name)));
  await gesture.moveBy(by / 2);
  await tester.pump();
  await gesture.moveBy(by / 2);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('predicts the positions of every order', (tester) async {
    final random = Random(2);
    T pick<T>(List<T> values) => values[random.nextInt(values.length)];

    for (var round = 0; round < 200; round++) {
      final count = 1 + random.nextInt(6);
      final flexible = {
        for (var i = 0; i < count; i++)
          if (random.nextInt(4) == 0) i,
      };
      final sizes = [
        for (var i = 0; i < count; i++) Size(10.0 + random.nextInt(50), 10.0 + random.nextInt(50)),
      ];
      final vertical = random.nextBool();
      final main = pick(MainAxisAlignment.values);
      final mainSize = pick(MainAxisSize.values);
      final cross = pick([
        CrossAxisAlignment.start,
        CrossAxisAlignment.center,
        CrossAxisAlignment.end,
        CrossAxisAlignment.stretch,
      ]);
      final text = pick(TextDirection.values);
      final down = pick(VerticalDirection.values);
      final spacing = random.nextInt(10).toDouble();

      Future<ReorderableRenderMixin> pumpOrder(List<int> order) async {
        final children = <Widget>[
          for (final i in order)
            if (flexible.contains(i))
              Expanded(
                key: ValueKey(i),
                flex: 1 + i,
                child: SizedBox.fromSize(size: sizes[i]),
              )
            else
              SizedBox.fromSize(key: ValueKey(i), size: sizes[i]),
        ];
        final build = vertical ? ReorderableColumn.new : ReorderableRow.new;
        await tester.pumpWidget(
          app(
            build(
              // A new state per order, so that nothing is animated.
              key: UniqueKey(),
              onReorder: (_, _) {},
              mainAxisAlignment: main,
              mainAxisSize: mainSize,
              crossAxisAlignment: cross,
              textDirection: text,
              verticalDirection: down,
              spacing: spacing,
              children: children,
            ),
          ),
        );
        return tester.renderObject(
          find.byWidgetPredicate((widget) => '${widget.runtimeType}' == '_AnimatedFlex'),
        ) as ReorderableRenderMixin;
      }

      final order = List<int>.generate(count, (i) => i)..shuffle(random);
      final predicted = (await pumpOrder(List.generate(count, (i) => i))).predictOffsets(order);
      final actual = (await pumpOrder(order)).childRects;
      for (var i = 0; i < count; i++) {
        expect(
          (predicted[i] - actual[i].topLeft).distance,
          lessThan(0.001),
          reason: 'round $round, position $i',
        );
      }
    }
  });

  testWidgets('reorders a column with items of different heights', (tester) async {
    final items = ['A', 'B', 'C', 'D'];
    const heights = {'A': 30.0, 'B': 100.0, 'C': 50.0, 'D': 70.0};
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => app(
          ReorderableColumn(
            needsLongPress: false,
            onReorder: (from, to) => setState(() => items.insert(to, items.removeAt(from))),
            children: [
              for (final name in items) Box(name, Size(200, heights[name]!), key: ValueKey(name)),
            ],
          ),
        ),
      ),
    );
    await tester.tap(box('A'));
    await tester.pump();
    await drag(tester, 'A', const Offset(0, 150));
    expect(items, ['B', 'C', 'A', 'D']);
    expect(find.text('A1'), findsOneWidget);
    expect(tester.getTopLeft(box('A')).dy, 150);
    await drag(tester, 'D', const Offset(0, -300));
    expect(items, ['D', 'B', 'C', 'A']);
  });

  testWidgets('reorders a right-to-left row', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      app(
        textDirection: TextDirection.rtl,
        ReorderableRow(
          needsLongPress: false,
          onReorder: (from, to) => log.add('$from>$to'),
          children: [
            for (final name in ['A', 'B', 'C']) Box(name, const Size(100, 50), key: ValueKey(name)),
          ],
        ),
      ),
    );
    expect(tester.getTopLeft(box('A')).dx, 500);
    await drag(tester, 'A', const Offset(-100, 0));
    await drag(tester, 'C', const Offset(200, 0));
    expect(log, ['0>1', '2>0']);
  });

  testWidgets('expanded items keep their size and state while dragged', (tester) async {
    final items = ['A', 'B', 'C'];
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => app(
          ReorderableRow(
            needsLongPress: false,
            onReorder: (from, to) => setState(() => items.insert(to, items.removeAt(from))),
            children: [
              for (final name in items)
                if (name == 'B')
                  Expanded(key: ValueKey(name), child: Box(name, const Size(10, 50)))
                else
                  Box(name, const Size(100, 50), key: ValueKey(name)),
            ],
          ),
        ),
      ),
    );
    await tester.tap(box('B'));
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(box('B')));
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(tester.getSize(box('B')), const Size(400, 50));
    expect(find.text('B1'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(items, ['A', 'C', 'B']);
    expect(tester.getRect(box('B')), const Rect.fromLTWH(200, 225, 400, 50));
    expect(find.text('B1'), findsOneWidget);
  });

  testWidgets('neighbors follow at once when an item changes its size', (tester) async {
    Widget build(double height) => app(
      ReorderableColumn(
        onReorder: (_, _) {},
        children: [
          Box('A', Size(100, height), key: const ValueKey('A')),
          const Box('B', Size(100, 50), key: ValueKey('B')),
        ],
      ),
    );
    await tester.pumpWidget(build(50));
    await tester.pumpWidget(build(120));
    expect(tester.getTopLeft(box('B')).dy, 120);
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(box('B')).dy, 120);
  });

  testWidgets('rejects baseline alignment', (tester) async {
    expect(
      () => ReorderableRow(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        onReorder: (_, _) {},
        children: const [],
      ),
      throwsAssertionError,
    );
  });
}
