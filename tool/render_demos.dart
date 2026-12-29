// Renders the frames of the README animations from the real widgets.
//
// flutter test tool/render_demos.dart
// for name in wrap row column table handles; do
//   ffmpeg -y -framerate 25 -i build/demos/$name/%04d.png -vf "scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" doc/$name.gif
// done
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reorder_kit/reorder_kit.dart';

const _frame = Duration(milliseconds: 40);
const _width = 640.0;

const _background = Color(0xff14171d);
const _surface = Color(0xff292f36);
const _ink = Color(0xff14171d);
const _green = Color(0xff75dfb4);
const _yellow = Color(0xfff5c451);
const _red = Color(0xffff9b8a);
const _blue = Color(0xffb5c3d6);

void main() {
  setUpAll(() async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    Future<ByteData> read(String name) async =>
        ByteData.sublistView(await File('$fonts/$name').readAsBytes());
    final roboto = FontLoader('Roboto');
    for (final style in ['Regular', 'Medium', 'Bold']) {
      roboto.addFont(read('Roboto-$style.ttf'));
    }
    await roboto.load();
    await (FontLoader('MaterialIcons')..addFont(read('MaterialIcons-Regular.otf'))).load();
  });

  testWidgets('wrap', (tester) async {
    final demo = await _Demo.start(tester, 'wrap', 210, const _WrapDemo());
    await demo.dragThereAndBack(find.text('Animation'), find.text('Dart'));
  });

  testWidgets('row', (tester) async {
    final demo = await _Demo.start(tester, 'row', 130, const _RowDemo());
    await demo.dragThereAndBack(find.text('Status'), find.text('Name'));
  });

  testWidgets('column', (tester) async {
    final demo = await _Demo.start(tester, 'column', 300, const _ColumnDemo());
    await demo.dragThereAndBack(find.text('Ship it'), find.text('Write the code'));
  });

  testWidgets('table', (tester) async {
    final demo = await _Demo.start(tester, 'table', 280, const _TableDemo());
    await demo.dragThereAndBack(find.text('Orange juice'), find.text('Coffee'));
  });

  testWidgets('handles', (tester) async {
    final demo = await _Demo.start(tester, 'handles', 220, const _HandlesDemo());
    final buttons = find.byIcon(Icons.add);
    for (var i = 0; i < 3; i++) {
      await demo.tap(buttons.first);
    }
    final handles = find.byIcon(Icons.drag_indicator);
    await demo.drag(tester.getCenter(handles.first), tester.getCenter(handles.at(4)));
    await demo.rest(30);
  });
}

/// Drives a demo with a visible pointer and saves every frame.
class _Demo {
  _Demo(this.tester, this.name);

  final WidgetTester tester;
  final String name;
  final _pointer = ValueNotifier((const Offset(_width - 40, 30), false));
  int _count = 0;

  static Future<_Demo> start(WidgetTester tester, String name, double height, Widget child) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = Size(_width, height) * 2;
    addTearDown(tester.view.reset);
    final demo = _Demo(tester, name);
    await tester.pumpWidget(
      RepaintBoundary(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: Brightness.dark,
            fontFamily: 'Roboto',
            scaffoldBackgroundColor: _background,
          ),
          builder: (context, app) => Stack(
            children: [
              app!,
              IgnorePointer(child: _PointerDot(demo._pointer)),
            ],
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.centerLeft,
              child: Padding(padding: const EdgeInsets.all(28), child: child),
            ),
          ),
        ),
      ),
    );
    await demo._hold(12);
    return demo;
  }

  Future<void> dragThereAndBack(Finder item, Finder target) async {
    final home = tester.getCenter(item);
    // Texts of different widths have different centers, so follow the left edge.
    final offset = home - tester.getTopLeft(item);
    await drag(home, tester.getTopLeft(target) + offset);
    await drag(tester.getCenter(item), home);
    await rest(4);
  }

  /// Moves the pointer out of the way.
  Future<void> rest(int frames) async {
    await _move(const Offset(_width - 40, 30), 14);
    await _hold(frames);
  }

  Future<void> tap(Finder button) async {
    await _move(tester.getCenter(button), 10);
    final gesture = await tester.startGesture(_pointer.value.$1);
    _pointer.value = (_pointer.value.$1, true);
    await _hold(3);
    await gesture.up();
    _pointer.value = (_pointer.value.$1, false);
    await _hold(4);
  }

  Future<void> drag(Offset from, Offset to) async {
    await _move(from, 14);
    final gesture = await tester.startGesture(from);
    _pointer.value = (from, true);
    await _hold(15);
    await _move(to, 30, gesture);
    await _hold(8);
    await gesture.up();
    _pointer.value = (to, false);
    await _hold(18);
  }

  Future<void> _move(Offset to, int frames, [TestGesture? gesture]) async {
    final (from, pressed) = _pointer.value;
    for (var i = 1; i <= frames; i++) {
      final position = Offset.lerp(from, to, Curves.easeInOut.transform(i / frames))!;
      _pointer.value = (position, pressed);
      await gesture?.moveTo(position);
      await _hold(1);
    }
  }

  Future<void> _hold(int frames) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(_frame);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first,
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final file = File('build/demos/$name/${'${_count++}'.padLeft(4, '0')}.png');
        await file.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      });
    }
  }
}

class _PointerDot extends StatelessWidget {
  const _PointerDot(this.pointer);

  final ValueNotifier<(Offset, bool)> pointer;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: pointer,
    builder: (context, value, _) {
      final (position, pressed) = value;
      final size = pressed ? 24.0 : 32.0;
      return Stack(
        children: [
          Positioned(
            left: position.dx - size / 2,
            top: position.dy - size / 2,
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: pressed ? 0.7 : 0.35),
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget _lift(BuildContext context, int index, Widget child) => Material(
  type: MaterialType.transparency,
  child: Transform.scale(scale: 1.06, child: child),
);

Widget _gap(BuildContext context, int index) => DecoratedBox(
  decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(10)),
);

class _Tile extends StatelessWidget {
  const _Tile(this.text, this.color, {super.key, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: _ink), const SizedBox(width: 6)],
        Text(
          text,
          style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _WrapDemo extends StatefulWidget {
  const _WrapDemo();

  @override
  State<_WrapDemo> createState() => _WrapDemoState();
}

class _WrapDemoState extends State<_WrapDemo> {
  final _tags = [
    ('Flutter', _blue),
    ('Dart', _green),
    ('Open source', _yellow),
    ('UI', _red),
    ('Desktop', _green),
    ('Drag and drop', _yellow),
    ('Web', _red),
    ('Animation', _green),
    ('Mobile', _yellow),
  ];

  @override
  Widget build(BuildContext context) => ReorderableWrap(
    spacing: 10,
    runSpacing: 10,
    canReorder: (index) => index != 0,
    feedbackBuilder: _lift,
    placeholderBuilder: _gap,
    onReorder: (oldIndex, newIndex) =>
        setState(() => _tags.insert(newIndex, _tags.removeAt(oldIndex))),
    children: [
      for (final (name, color) in _tags)
        _Tile(name, color, key: ValueKey(name), icon: name == 'Flutter' ? Icons.push_pin : null),
    ],
  );
}

class _RowDemo extends StatefulWidget {
  const _RowDemo();

  @override
  State<_RowDemo> createState() => _RowDemoState();
}

class _RowDemoState extends State<_RowDemo> {
  final _columns = [('Name', _green, 2), ('Date', _yellow, 1), ('Status', _red, 1)];

  @override
  Widget build(BuildContext context) => ReorderableRow(
    spacing: 10,
    feedbackBuilder: _lift,
    placeholderBuilder: _gap,
    onReorder: (oldIndex, newIndex) =>
        setState(() => _columns.insert(newIndex, _columns.removeAt(oldIndex))),
    children: [
      for (final (name, color, flex) in _columns)
        Expanded(key: ValueKey(name), flex: flex, child: _Tile(name, color)),
    ],
  );
}

class _ColumnDemo extends StatefulWidget {
  const _ColumnDemo();

  @override
  State<_ColumnDemo> createState() => _ColumnDemoState();
}

class _ColumnDemoState extends State<_ColumnDemo> {
  final _tasks = [
    ('Write the code', _green),
    ('Test it', _yellow),
    ('Document it', _blue),
    ('Ship it', _red),
  ];

  @override
  Widget build(BuildContext context) => ReorderableColumn(
    spacing: 10,
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    feedbackBuilder: (context, index, child) => Material(
      type: MaterialType.transparency,
      child: Transform.scale(scale: 1.03, child: child),
    ),
    placeholderBuilder: _gap,
    onReorder: (oldIndex, newIndex) =>
        setState(() => _tasks.insert(newIndex, _tasks.removeAt(oldIndex))),
    children: [for (final (name, color) in _tasks) _Tile(name, color, key: ValueKey(name))],
  );
}

class _TableDemo extends StatefulWidget {
  const _TableDemo();

  @override
  State<_TableDemo> createState() => _TableDemoState();
}

class _TableDemoState extends State<_TableDemo> {
  final _products = [
    ('Coffee', '3.20', '12'),
    ('Croissant', '2.40', '8'),
    ('Orange juice', '4.50', '5'),
  ];

  static Widget _cell(String text, {bool header = false}) => Padding(
    padding: const EdgeInsets.all(14),
    child: Text(
      text,
      style: TextStyle(
        color: header ? _ink : Colors.white,
        fontSize: 18,
        fontWeight: header ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ReorderableTable(
    border: TableBorder.all(color: const Color(0xff4a535e)),
    columnWidths: const {1: FixedColumnWidth(120), 2: FixedColumnWidth(120)},
    canReorder: (index) => index != 0,
    feedbackBuilder: (context, index, child) =>
        Material(color: const Color(0xff3d6a5a), child: child),
    placeholderBuilder: (context, index) => const ColoredBox(color: _surface),
    onReorder: (oldIndex, newIndex) =>
        setState(() => _products.insert(newIndex - 1, _products.removeAt(oldIndex - 1))),
    children: [
      TableRow(
        key: const ValueKey('header'),
        decoration: const BoxDecoration(color: _green),
        children: [
          _cell('Product', header: true),
          _cell('Price', header: true),
          _cell('Stock', header: true),
        ],
      ),
      for (final (name, price, stock) in _products)
        TableRow(key: ValueKey(name), children: [_cell(name), _cell(price), _cell(stock)]),
    ],
  );
}

class _HandlesDemo extends StatefulWidget {
  const _HandlesDemo();

  @override
  State<_HandlesDemo> createState() => _HandlesDemoState();
}

class _HandlesDemoState extends State<_HandlesDemo> {
  final _cards = [
    ('Apples', _green),
    ('Bread', _yellow),
    ('Cheese', _red),
    ('Dates', _blue),
    ('Eggs', _green),
    ('Figs', _yellow),
  ];

  @override
  Widget build(BuildContext context) => ReorderableWrap(
    spacing: 10,
    runSpacing: 10,
    useDragHandles: true,
    feedbackBuilder: _lift,
    placeholderBuilder: _gap,
    onReorder: (oldIndex, newIndex) =>
        setState(() => _cards.insert(newIndex, _cards.removeAt(oldIndex))),
    children: [for (final (name, color) in _cards) _Counter(name, color, key: ValueKey(name))],
  );
}

class _Counter extends StatefulWidget {
  const _Counter(this.name, this.color, {super.key});

  final String name;
  final Color color;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Container(
    width: 184,
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(10)),
    child: Row(
      children: [
        const ReorderableDragHandle(
          child: Padding(
            padding: EdgeInsets.all(10),
            child: Icon(Icons.drag_indicator, color: _ink),
          ),
        ),
        Expanded(
          child: Text(
            '${widget.name}  $_count',
            style: const TextStyle(color: _ink, fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          onPressed: () => setState(() => _count++),
          icon: const Icon(Icons.add, color: _ink),
        ),
      ],
    ),
  );
}
