## 0.1.1

- Rewrote the README as a full guide with animations, an option table, FAQ and troubleshooting.
- No changes to the library.

## 0.1.0

First public release.

- `ReorderableWrap`, `ReorderableRow`, `ReorderableColumn` and `ReorderableTable`.
- Items keep their state, can be pinned with `canReorder`, and glide to their new place.
- Drags start by long press, immediately, or only from a `ReorderableDragHandle`.
- Scroll views scroll while an item is dragged to their edge.

## 0.1.0-dev.3

- Added `ReorderableTable` to reorder the rows of a table.

## 0.1.0-dev.2

- Added `ReorderableRow` and `ReorderableColumn`, including `Expanded` and `Flexible` items.
- **Breaking:** renamed `ReorderableWrapDragHandle` to `ReorderableDragHandle`, as it now works in all layouts.
- Neighbors no longer glide when an item only changes its size, which could make items overlap.

## 0.1.0-dev.1

- First prototype with `ReorderableWrap` and a drag handle.
