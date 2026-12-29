import 'package:material_ui/material_ui.dart';
import 'package:reorder_kit/reorder_kit.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'reorder_kit',
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    home: const ExamplePage(),
  );
}

class ExamplePage extends StatefulWidget {
  const ExamplePage({super.key});

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage> {
  final _tags = [
    'Flutter',
    'Dart',
    'Open source',
    'UI',
    'Animation',
    'Drag and drop',
    'Web',
    'Desktop',
  ];
  final _counters = [for (var i = 1; i <= 6; i++) 'Card $i'];

  final _tasks = ['Write the code', 'Test it', 'Ship it'];
  final _columns = ['Name', 'Date', 'Status'];

  Widget _lift(BuildContext context, int index, Widget child) => Material(
    type: MaterialType.transparency,
    child: Transform.scale(scale: 1.05, child: child),
  );

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('reorder_kit')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Drag the tags. "Pinned" stays first.', style: titles),
          const SizedBox(height: 12),
          ReorderableWrap(
            spacing: 8,
            runSpacing: 8,
            needsLongPress: false,
            canReorder: (index) => index != 0,
            feedbackBuilder: _lift,
            onReorder: (oldIndex, newIndex) =>
                setState(() => _tags.insert(newIndex - 1, _tags.removeAt(oldIndex - 1))),
            children: [
              const Chip(
                key: ValueKey('pinned'),
                avatar: Icon(Icons.push_pin),
                label: Text('Pinned'),
              ),
              for (final tag in _tags) Chip(key: ValueKey(tag), label: Text(tag)),
            ],
          ),
          const SizedBox(height: 32),
          Text('Drag by the handle. Counters keep their value.', style: titles),
          const SizedBox(height: 12),
          ReorderableWrap(
            spacing: 12,
            runSpacing: 12,
            useDragHandles: true,
            feedbackBuilder: _lift,
            placeholderBuilder: (context, index) => DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onReorder: (oldIndex, newIndex) =>
                setState(() => _counters.insert(newIndex, _counters.removeAt(oldIndex))),
            children: [for (final name in _counters) CounterCard(key: ValueKey(name), name: name)],
          ),
          const SizedBox(height: 32),
          Text('A row with expanded items.', style: titles),
          const SizedBox(height: 12),
          ReorderableRow(
            spacing: 8,
            needsLongPress: false,
            feedbackBuilder: _lift,
            onReorder: (oldIndex, newIndex) =>
                setState(() => _columns.insert(newIndex, _columns.removeAt(oldIndex))),
            children: [
              for (final name in _columns)
                Expanded(
                  key: ValueKey(name),
                  flex: name == 'Name' ? 2 : 1,
                  child: Card.filled(
                    margin: EdgeInsets.zero,
                    child: Padding(padding: const EdgeInsets.all(12), child: Text(name)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 32),
          Text('A column. Long press to drag.', style: titles),
          const SizedBox(height: 12),
          ReorderableColumn(
            spacing: 4,
            feedbackBuilder: _lift,
            onReorder: (oldIndex, newIndex) =>
                setState(() => _tasks.insert(newIndex, _tasks.removeAt(oldIndex))),
            children: [
              for (final task in _tasks)
                Card(
                  key: ValueKey(task),
                  margin: EdgeInsets.zero,
                  child: ListTile(title: Text(task)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class CounterCard extends StatefulWidget {
  const CounterCard({super.key, required this.name});

  final String name;

  @override
  State<CounterCard> createState() => _CounterCardState();
}

class _CounterCardState extends State<CounterCard> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ReorderableDragHandle(
            child: Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_indicator)),
          ),
          Text(widget.name),
          TextButton(onPressed: () => setState(() => _count++), child: Text('$_count')),
        ],
      ),
    ),
  );
}
