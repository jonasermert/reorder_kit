# Reorder Kit

[![pub package](https://img.shields.io/pub/v/reorder_kit.svg)](https://pub.dev/packages/reorder_kit)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

![Reorder Kit · Drag, drop, done.](doc/banner.svg)

**Reorder Kit** lets users rearrange the children of a `Wrap`, `Row`, `Column` or `Table` by drag and drop. Replace the layout with its reorderable version, give every child a key and update your list in one callback.

- **State is kept.** Text fields, counters and running animations survive the drag and the drop.
- **Items glide.** Neighbors make room while you drag, and the dropped item settles into its slot.
- **You decide what moves.** Pin single items, or start drags by long press, immediately or only from a handle.
- **Scroll views follow.** Drag an item to the edge and the page scrolls.

It has no dependencies besides Flutter.

![Animation: the tag Animation is dragged to the front of a wrap and back. The other tags glide aside, the pinned tag Flutter stays first.](doc/wrap.gif)

*`ReorderableWrap` with a pinned first item.*

## Table of contents

<details open>
<summary><strong>Chapter overview</strong></summary>

1. **Get started**
   - [Quick start](#quick-start)
   - [Installation](#installation)
   - [Run the demo](#run-the-demo)

2. **Choose a layout**
   - [Which widget to use](#which-widget-to-use)
   - [Wrap](#wrap)
   - [Row and Column](#row-and-column)
   - [Table](#table)

3. **Adjust the dragging**
   - [How a drag starts](#how-a-drag-starts)
   - [Drag handles](#drag-handles)
   - [Pinned items](#pinned-items)
   - [Look of the dragged item](#look-of-the-dragged-item)
   - [All options](#all-options)

4. **Understand the package**
   - [How it works](#how-it-works)
   - [Known limits](#known-limits)
   - [FAQ](#faq)
   - [Troubleshooting](#troubleshooting)

5. **Follow the project**
   - [Coming from reorderables](#coming-from-reorderables)
   - [Development and tests](#development-and-tests)
   - [Changelog](CHANGELOG.md)
   - [License](#license)

</details>

## Quick start

1. Add the package:

   ```sh
   flutter pub add reorder_kit
   ```

2. Use `ReorderableWrap` where you would use a `Wrap`:

   ```dart
   import 'package:flutter/widgets.dart';
   import 'package:reorder_kit/reorder_kit.dart';

   class Tags extends StatefulWidget {
     const Tags({super.key});

     @override
     State<Tags> createState() => _TagsState();
   }

   class _TagsState extends State<Tags> {
     final tags = ['Flutter', 'Dart', 'Web', 'Desktop'];

     @override
     Widget build(BuildContext context) => ReorderableWrap(
       spacing: 8,
       runSpacing: 8,
       onReorder: (oldIndex, newIndex) {
         setState(() => tags.insert(newIndex, tags.removeAt(oldIndex)));
       },
       children: [for (final tag in tags) Text(tag, key: ValueKey(tag))],
     );
   }
   ```

3. Place `Tags` on a page of your app, long press a tag and drag it.

> **Every child needs a unique key.** Take it from your data, such as an ID. An index does not work, because it changes when items move.

`newIndex` is the position after the item was removed, so `insert` and `removeAt` are all you need. There is no index to correct.

## Installation

| Requirement | Version |
| --- | --- |
| Flutter | 3.50 or later |
| Dart | 3.14 or later |

`flutter pub add` writes the dependency for you. To add it by hand, edit `pubspec.yaml`:

```yaml
dependencies:
  reorder_kit: ^0.1.0
```

This is an early release. Until 1.0.0, minor versions may change the API. The [changelog](CHANGELOG.md) marks such changes as breaking.

### Run the demo

The [example app](example/lib/main.dart) shows all four layouts on one page.

```sh
git clone https://github.com/jonasermert/reorder_kit.git
cd reorder_kit/example
flutter run
```

## Which widget to use

| Your layout | Use |
| --- | --- |
| Tags, chips or cards that flow over several lines | [`ReorderableWrap`](#wrap) |
| Tabs or columns next to each other | [`ReorderableRow`](#row-and-column) |
| A short list, for example within a form | [`ReorderableColumn`](#row-and-column) |
| Rows with aligned cells | [`ReorderableTable`](#table) |
| A long list that scrolls by itself | Flutter's `ReorderableListView`, which builds only the visible items |

Each widget takes the layout options of the one it replaces, such as `spacing` or `alignment`, plus the [options for dragging](#all-options). The snippets below assume a list in a `State`, as in the [quick start](#quick-start).

### Wrap

Items may have different sizes. The gap appears where the item will land, even if that changes the line breaks.

```dart
ReorderableWrap(
  spacing: 8,
  runSpacing: 8,
  onReorder: (oldIndex, newIndex) {
    setState(() => tags.insert(newIndex, tags.removeAt(oldIndex)));
  },
  children: [for (final tag in tags) Chip(key: ValueKey(tag), label: Text(tag))],
)
```

### Row and Column

![Animation: three expanded items in a row. The item Status is dragged to the front and back.](doc/row.gif)

To let an item fill the free space, use an `Expanded` or `Flexible` directly as child and give it the key:

```dart
ReorderableRow(
  spacing: 8,
  onReorder: (oldIndex, newIndex) {
    setState(() => columns.insert(newIndex, columns.removeAt(oldIndex)));
  },
  children: [
    for (final column in columns) Expanded(key: ValueKey(column), child: Text(column)),
  ],
)
```

`ReorderableColumn` works the same from top to bottom.

![Animation: four tasks in a column. The last one is dragged to the top and back.](doc/column.gif)

### Table

![Animation: a table with a pinned header row. The row Orange juice is dragged to the top and back.](doc/table.gif)

Pass the same `TableRow`s as for a `Table`, each with a key. Columns keep their width while a row is dragged.

```dart
ReorderableTable(
  canReorder: (index) => index != 0, // Keeps the header in place.
  onReorder: (oldIndex, newIndex) {
    // The header is row 0, so the products start at row 1.
    setState(() => products.insert(newIndex - 1, products.removeAt(oldIndex - 1)));
  },
  children: [
    const TableRow(
      key: ValueKey('header'),
      children: [Text('Product'), Text('Price')],
    ),
    for (final product in products)
      TableRow(
        key: ValueKey(product.name),
        children: [Text(product.name), Text(product.price)],
      ),
  ],
)
```

The border belongs to the table, so the dragged row is shown without it. Use [`feedbackBuilder`](#look-of-the-dragged-item) to give the row a background of its own.

## How a drag starts

| You want | Set |
| --- | --- |
| Long press, then drag. Suits touch and pages that scroll. | Nothing, this is the default |
| Drag at once. Suits the mouse and pages that do not scroll. | `needsLongPress: false` |
| Drag only from a handle. Suits items with buttons or text fields. | `useDragHandles: true` |
| No dragging for now | `enabled: false` |

### Drag handles

![Animation: a counter on a card is raised to 3. The card is then dragged by its handle and keeps the count.](doc/handles.gif)

Put a `ReorderableDragHandle` anywhere inside the item. A drag from the handle always starts at once.

```dart
ReorderableColumn(
  useDragHandles: true,
  onReorder: (oldIndex, newIndex) {
    setState(() => tasks.insert(newIndex, tasks.removeAt(oldIndex)));
  },
  children: [
    for (final task in tasks)
      Row(
        key: ValueKey(task),
        children: [
          const ReorderableDragHandle(child: Icon(Icons.drag_indicator)),
          Expanded(child: Text(task)),
        ],
      ),
  ],
)
```

Without `useDragHandles`, handles work too, but the rest of the item can be dragged as well.

### Pinned items

`canReorder` decides for each index whether the item takes part. A pinned item cannot be dragged, and no other item can be moved past it. This keeps a header first or an "Add" button last:

```dart
canReorder: (index) => index != tags.length, // The button follows the tags.
```

### Look of the dragged item

By default the item looks the same while it is dragged, and its slot is empty. Two builders change that:

```dart
feedbackBuilder: (context, index, child) => Transform.scale(scale: 1.05, child: child),
placeholderBuilder: (context, index) => const ColoredBox(color: Color(0x22000000)),
```

Always include `child` in the feedback. It is the item itself, not a copy.

### All options

These options work in all four widgets. Only `onReorder` and `children` are required.

| Option | Default | Meaning |
| --- | --- | --- |
| `onReorder` | required | Called on drop with the old and the new index if the order changed |
| `onReorderStarted` | none | Called with the index when a drag starts |
| `onNoReorder` | none | Called with the index when an item is dropped where it was |
| `enabled` | `true` | Whether items can be dragged at all |
| `canReorder` | all items | Whether the item at an index takes part, see [pinned items](#pinned-items) |
| `needsLongPress` | `true` | Whether a drag starts after a long press or at once |
| `useDragHandles` | `false` | Whether items can only be dragged by a [handle](#drag-handles) |
| `feedbackBuilder` | unchanged item | Decorates the dragged item |
| `placeholderBuilder` | empty gap | Fills the slot the item will drop into |
| `animationDuration` | 200 ms | How long items take to move |
| `animationCurve` | `Curves.easeOutCubic` | The curve items move with |

The [API reference](https://pub.dev/documentation/reorder_kit/latest/) describes the layout options of each widget.

## How it works

- **One widget, two places.** The dragged item moves into the app's `Overlay` and back, instead of being built a second time. That is why it keeps its state.
- **Closest slot wins.** For every possible position, the layout calculates where the item would end up. It picks the slot closest to the dragged item. The result depends only on the pointer, so items do not flicker between two positions.
- **Your list stays in charge.** While you drag, only the display changes. `onReorder` is called once, right when the item is dropped.

## Known limits

- All children are built and laid out, as in the layouts they replace. The widgets are not meant for very long lists.
- Items cannot be reordered by keyboard or screen reader yet. A table row is hidden from screen readers while it is dragged.
- `ReorderableTable` reorders rows, not columns.
- `ReorderableRow` and `ReorderableColumn` do not support `Spacer` or `CrossAxisAlignment.baseline`.
- Items cannot be dragged from one layout into another.
- The dragged item does not follow scaling or rotation applied by its ancestors.
- Automated tests cover all layouts. Touch on physical devices has not been tested yet.

## FAQ

**Which platforms does it support?** The package is written in Dart only and has no platform code, so it can be used wherever Flutter runs.

**Does the layout scroll?** Not by itself, like the layouts it replaces. Put it into a `SingleChildScrollView` or `ListView`. That view then scrolls when an item is dragged to its edge.

**Do I need Material?** No. The package uses only Flutter's widgets layer. The app needs an `Overlay`, which every `Navigator` provides.

**What if the list changes during a drag?** If items are added, removed or moved, the drag ends without calling `onReorder`.

**Does it respect reduced motion?** Yes. If the system disables animations, items move without them.

## Troubleshooting

| Problem | Solution |
| --- | --- |
| "Every child of … must have a key" or "Every row of …" | Give each direct child a key. For `Expanded` items, the key belongs on the `Expanded`. |
| "… must have unique keys" | Two children or rows share a key. Use an ID instead of a name that can occur twice. |
| "No Overlay widget found" | Place the layout below a `Navigator`, for example in the `home` of your app. |
| "Incorrect use of ParentDataWidget" | Use `Expanded` or `Flexible` directly as child, not inside another widget, and replace `Spacer`. |
| The item jumps back after the drop | Update your list in `onReorder` and call `setState`. |
| The page does not scroll by touch | Items take over the gesture with `needsLongPress: false`. Use a long press or [drag handles](#drag-handles). |
| The dragged item has no background | Wrap `child` in `feedbackBuilder`, for example with a `Material`. |

## Coming from `reorderables`

| `reorderables` | `reorder_kit` |
| --- | --- |
| Keys are optional in some layouts | Every child needs a unique key |
| `onReorder` | The same, `newIndex` is the index after removal |
| `needsLongPressDraggable` | `needsLongPress` |
| `buildDraggableFeedback` | `feedbackBuilder`, which receives the index instead of constraints |

## Development and tests

Problems and ideas are welcome in the [issues](https://github.com/jonasermert/reorder_kit/issues). Run these commands from the repository root:

```sh
flutter pub get
dart format --line-length 100 lib test example/lib tool
flutter analyze
flutter test
```

| Area | What the tests check |
| --- | --- |
| [Wrap](test/reorderable_wrap_test.dart) | Dragging, state, pinned items, handles, cancelled drags, scrolling |
| [Row and Column](test/reorderable_flex_test.dart) | Both directions, right-to-left, expanded items and their state |
| [Table](test/reorderable_table_test.dart) | Pinned header, column widths, cell state, screen reader roles, same layout as Flutter's `Table` |
| [Wrap geometry](test/wrap_layout_test.dart) | Predicted positions compared with Flutter's `Wrap` |

The animations above are rendered from the real widgets by [`tool/render_demos.dart`](tool/render_demos.dart).

## License

[MIT](LICENSE)
