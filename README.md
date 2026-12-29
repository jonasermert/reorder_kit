# reorder_kit

Drag-and-drop reordering for `Wrap`, `Row`, `Column` and `Table` layouts.

This is an early release: until 1.0.0, minor versions may change the API.

- Items keep their state while dragged and after being dropped.
- Pin individual items with `canReorder`.
- Drag by long press, immediately, or only by a handle.
- Items glide to their new place, and scroll views scroll at the edges.

## Getting started

```bash
flutter pub add reorder_kit
```

```dart
import 'package:reorder_kit/reorder_kit.dart';
```

## Usage

Every child needs a unique key. Update your list in `onReorder`:

```dart
ReorderableWrap(
  spacing: 8,
  runSpacing: 8,
  canReorder: (index) => index != 0, // pin the first item
  onReorder: (oldIndex, newIndex) {
    setState(() => tags.insert(newIndex, tags.removeAt(oldIndex)));
  },
  children: [
    for (final tag in tags) Chip(key: ValueKey(tag), label: Text(tag)),
  ],
)
```

`ReorderableRow` and `ReorderableColumn` take the same options and otherwise
work like `Row` and `Column`. To let an item fill the free space, use an
`Expanded` or `Flexible` with a key directly as child.

`ReorderableTable` reorders the rows of a `Table`. Pass the same `TableRow`s,
each with a unique key, and pin a header row with `canReorder`. Columns keep
their width while a row is dragged. The table draws its border itself, so use
`feedbackBuilder` to decorate the dragged row.

For drag handles, set `useDragHandles: true` and put a
`ReorderableDragHandle` inside each item.

## Coming from `reorderables`

- Every child needs a unique key.
- `onReorder` works the same: `newIndex` is the index after removal.
- `needsLongPressDraggable` is now `needsLongPress`.
- `buildDraggableFeedback` is now `feedbackBuilder`.

## Limitations

- A pinned item is a barrier: other items cannot be moved past it.
- All children are built and laid out, as in the layouts they replace. Not meant for very long lists.
- The dragged item does not follow scaling or rotation applied by ancestors.
- No keyboard or screen reader reordering yet.
- `ReorderableRow` does not support `CrossAxisAlignment.baseline`, and neither variant supports `Spacer`.
- `ReorderableTable` reorders rows, not columns.
- A table row is hidden from screen readers while it is dragged.
