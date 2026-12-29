# reorder_kit

Drag-and-drop reordering for `Wrap`, `Row` and `Column` layouts. **Prototype, API may change.**

- Items keep their state while dragged and after being dropped.
- Pin individual items with `canReorder`.
- Drag by long press, immediately, or only by a handle.
- Items glide to their new place, and scroll views scroll at the edges.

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

For drag handles, set `useDragHandles: true` and put a
`ReorderableDragHandle` inside each item.

## Coming from `reorderables`

- Every child needs a unique key.
- `onReorder` works the same: `newIndex` is the index after removal.
- `needsLongPressDraggable` is now `needsLongPress`.
- `buildDraggableFeedback` is now `feedbackBuilder`.

## Limitations

- A pinned item is a barrier: other items cannot be moved past it.
- All children are built and laid out, as in `Wrap`, `Row` and `Column`. Not meant for very long lists.
- The dragged item does not follow scaling or rotation applied by ancestors.
- No keyboard or screen reader reordering yet.
- `ReorderableRow` does not support `CrossAxisAlignment.baseline`, and neither variant supports `Spacer`.
- No `Table` variant yet.
