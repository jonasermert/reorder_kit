import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reorder_kit/reorder_kit.dart';

int inits = 0;

/// A 100x50 box that counts taps, to observe whether its state survives.
class Item extends StatefulWidget {
  Item(this.name, {this.width = 100, this.handle = false}) : super(key: ValueKey(name));

  final String name;
  final double width;
  final bool handle;

  @override
  State<Item> createState() => _ItemState();
}

class _ItemState extends State<Item> {
  int taps = 0;

  @override
  void initState() {
    super.initState();
    inits++;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    height: 50,
    child: InkWell(
      onTap: () => setState(() => taps++),
      child: Row(
        children: [
          Text('${widget.name}$taps'),
          if (widget.handle)
            const ReorderableWrapDragHandle(
              child: SizedBox(width: 20, height: 20, child: Text('=')),
            ),
        ],
      ),
    ),
  );
}

class Harness extends StatefulWidget {
  const Harness({
    super.key,
    required this.items,
    this.canReorder,
    this.needsLongPress = false,
    this.handles = false,
    this.accept = true,
    this.widths = const {},
    this.rtl = false,
    this.scroll = false,
  });

  final List<String> items;
  final bool Function(int)? canReorder;
  final bool needsLongPress;
  final bool handles;
  final bool accept;
  final Map<String, double> widths;
  final bool rtl;
  final bool scroll;

  @override
  State<Harness> createState() => HarnessState();
}

class HarnessState extends State<Harness> {
  late List<String> items = [...widget.items];
  final log = <String>[];

  void change(VoidCallback callback) => setState(callback);

  @override
  Widget build(BuildContext context) {
    final wrap = ReorderableWrap(
      canReorder: widget.canReorder,
      needsLongPress: widget.needsLongPress,
      useDragHandles: widget.handles,
      onReorderStarted: (index) => log.add('start $index'),
      onNoReorder: (index) => log.add('none $index'),
      onReorder: (from, to) {
        log.add('$from>$to');
        if (widget.accept) setState(() => items.insert(to, items.removeAt(from)));
      },
      children: [
        for (final name in items)
          Item(name, width: widget.widths[name] ?? 100, handle: widget.handles),
      ],
    );
    return MaterialApp(
      home: Directionality(
        textDirection: widget.rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Material(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: widget.scroll ? SingleChildScrollView(child: wrap) : wrap,
            ),
          ),
        ),
      ),
    );
  }
}

const letters = ['A', 'B', 'C', 'D', 'E', 'F'];

HarnessState stateOf(WidgetTester tester) => tester.state(find.byType(Harness));

Offset centerOf(WidgetTester tester, String name) => tester.getCenter(find.byKey(ValueKey(name)));

Future<TestGesture> pickUp(WidgetTester tester, String name) async {
  final gesture = await tester.startGesture(centerOf(tester, name));
  await gesture.moveBy(const Offset(0, 20));
  await gesture.moveBy(const Offset(0, -20));
  await tester.pump();
  return gesture;
}

void main() {
  setUp(() => inits = 0);

  testWidgets('moves an item to another run', (tester) async {
    await tester.pumpWidget(const Harness(items: letters));
    final target = centerOf(tester, 'E');
    final gesture = await pickUp(tester, 'A');
    await gesture.moveTo(target);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).items, ['B', 'C', 'D', 'E', 'A', 'F']);
    expect(stateOf(tester).log, ['start 0', '0>4']);
    expect(centerOf(tester, 'A'), target);
  });

  testWidgets('moves backwards and in right-to-left layouts', (tester) async {
    await tester.pumpWidget(const Harness(items: letters, rtl: true));
    expect(centerOf(tester, 'A').dx, greaterThan(centerOf(tester, 'C').dx));
    final target = centerOf(tester, 'B');
    final gesture = await pickUp(tester, 'F');
    await gesture.moveTo(target);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).items, ['A', 'F', 'B', 'C', 'D', 'E']);
  });

  testWidgets('keeps item state during and after a drag', (tester) async {
    await tester.pumpWidget(const Harness(items: letters));
    await tester.tap(find.byKey(const ValueKey('A')));
    await tester.pumpAndSettle();
    expect(find.text('A1'), findsOneWidget);
    final gesture = await pickUp(tester, 'A');
    expect(find.text('A1'), findsOneWidget);
    await gesture.moveBy(const Offset(200, 50));
    await tester.pump();
    expect(find.text('A1'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('A1'), findsOneWidget);
    expect(stateOf(tester).items.last, 'A');
    expect(inits, letters.length);
  });

  testWidgets('the dragged item follows the pointer', (tester) async {
    await tester.pumpWidget(const Harness(items: letters));
    final start = centerOf(tester, 'B');
    final gesture = await pickUp(tester, 'B');
    await gesture.moveBy(const Offset(33, 44));
    await tester.pump();
    expect(centerOf(tester, 'B'), start + const Offset(33, 44));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('displaced items glide instead of jumping', (tester) async {
    await tester.pumpWidget(const Harness(items: letters));
    final from = centerOf(tester, 'B');
    final gesture = await pickUp(tester, 'A');
    await gesture.moveTo(from);
    await tester.pump();
    expect(centerOf(tester, 'B'), from);
    await tester.pump(const Duration(milliseconds: 50));
    expect(centerOf(tester, 'B').dx, inExclusiveRange(from.dx - 100, from.dx));
    await tester.pumpAndSettle();
    expect(centerOf(tester, 'B'), from - const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('pinned items cannot be dragged or passed', (tester) async {
    await tester.pumpWidget(Harness(items: letters, canReorder: (index) => index != 3));
    var gesture = await pickUp(tester, 'D');
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).log, isEmpty);

    final target = centerOf(tester, 'F');
    gesture = await pickUp(tester, 'A');
    await gesture.moveTo(target);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).items, ['B', 'C', 'A', 'D', 'E', 'F']);
  });

  testWidgets('with handles, only the handle starts a drag', (tester) async {
    await tester.pumpWidget(const Harness(items: letters, handles: true));
    var gesture = await tester.startGesture(
      tester.getTopLeft(find.byKey(const ValueKey('A'))) + const Offset(90, 5),
    );
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).log, isEmpty);

    gesture = await tester.startGesture(tester.getCenter(find.text('=').first));
    await gesture.moveBy(const Offset(50, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(50, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).items, ['B', 'A', 'C', 'D', 'E', 'F']);
  });

  testWidgets('long press is required when requested', (tester) async {
    await tester.pumpWidget(const Harness(items: letters, needsLongPress: true));
    var gesture = await pickUp(tester, 'A');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).log, isEmpty);

    gesture = await tester.startGesture(centerOf(tester, 'A'));
    await tester.pump(const Duration(seconds: 1));
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).log, ['start 0', '0>1']);
  });

  testWidgets('reports drops in place, cancelled and rejected drags', (tester) async {
    await tester.pumpWidget(const Harness(items: letters, accept: false));
    final home = centerOf(tester, 'A');
    var gesture = await pickUp(tester, 'A');
    await gesture.up();
    await tester.pumpAndSettle();
    gesture = await pickUp(tester, 'A');
    await gesture.moveBy(const Offset(200, 0));
    await gesture.cancel();
    await tester.pumpAndSettle();
    gesture = await pickUp(tester, 'A');
    await gesture.moveBy(const Offset(200, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).log, ['start 0', 'none 0', 'start 0', 'none 0', 'start 0', '0>2']);
    expect(centerOf(tester, 'A'), home);
  });

  testWidgets('a resting pointer never causes further moves', (tester) async {
    await tester.pumpWidget(
      const Harness(items: letters, widths: {'A': 40, 'B': 180, 'C': 60, 'D': 250}),
    );
    final gesture = await pickUp(tester, 'A');
    for (var x = 0.0; x <= 300; x += 15) {
      for (var y = 10.0; y <= 200; y += 30) {
        Map<String, Offset> positions() => {
          for (final name in letters.skip(1)) name: centerOf(tester, name),
        };
        // On the grid some points are exactly as far from two slots, so there
        // only a pointer that does not move at all must be stable.
        final onGrid = Offset(x, y);
        await gesture.moveTo(onGrid);
        await tester.pumpAndSettle();
        var before = positions();
        for (var i = 0; i < 3; i++) {
          await gesture.moveTo(onGrid);
          await tester.pumpAndSettle();
          expect(positions(), before);
        }
        final offGrid = Offset(x + 3.7, y + 1.3);
        await gesture.moveTo(offGrid);
        await tester.pumpAndSettle();
        before = positions();
        await gesture.moveTo(offGrid + const Offset(0.01, 0));
        await tester.pumpAndSettle();
        expect(positions(), before);
      }
    }
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('gives up when the items change during a drag', (tester) async {
    await tester.pumpWidget(const Harness(items: letters));
    final gesture = await pickUp(tester, 'A');
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    stateOf(tester).change(() => stateOf(tester).items.remove('C'));
    await tester.pump();
    await gesture.moveBy(const Offset(10, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(stateOf(tester).log, ['start 0']);
    expect(stateOf(tester).items, ['A', 'B', 'D', 'E', 'F']);
  });

  testWidgets('survives removal during a drag and while settling', (tester) async {
    await tester.pumpWidget(const Harness(items: letters));
    var gesture = await pickUp(tester, 'A');
    await tester.pumpWidget(const SizedBox());
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.pumpWidget(const Harness(items: letters));
    gesture = await pickUp(tester, 'A');
    await gesture.moveBy(const Offset(100, 0));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 20));
    final state = stateOf(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(state.log, ['start 0', '0>1']);
  });

  testWidgets('scrolls at the edge of a scroll view', (tester) async {
    final many = [for (var i = 0; i < 90; i++) 'I$i'];
    await tester.pumpWidget(Harness(items: many, scroll: true));
    final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    final gesture = await pickUp(tester, 'I0');
    await gesture.moveTo(const Offset(50, 590));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(position.pixels, greaterThan(100));
    await gesture.up();
    await tester.pumpAndSettle();
    // Dropped where it is seen, although the pointer did not move meanwhile.
    expect(stateOf(tester).items.indexOf('I0'), greaterThan(36));
  });

  testWidgets('requires unique keys', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReorderableWrap(onReorder: (_, _) {}, children: const [SizedBox()]),
      ),
    );
    expect(tester.takeException(), isFlutterError);
  });
}
