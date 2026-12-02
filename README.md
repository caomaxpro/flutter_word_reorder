# flutter_word_reorder

For a more general wrapping sorter that accepts arbitrary widgets, see [drag_sortable_wrap](https://github.com/caomaxpro/drag_sortable_wrap). Its example app includes a word-sorting demonstration based on this package.

A reusable Flutter widget for dragging words into order, including across wrapped rows. It is based on the word-tile prototype in `mobile_custom_ui` and has no dependency on CaoAlarm.

The original visual tile component is retained in `reference/draggable_word.dart.txt` for comparison. The layout and drag algorithm have been reimplemented as a standalone widget.

## Use

Add the package to your Flutter app:

```yaml
dependencies:
  flutter_word_reorder:
    git:
      url: https://github.com/caomaxpro/flutter_word_reorder.git
```

```dart
import 'package:flutter_word_reorder/flutter_word_reorder.dart';

// Inside a State object:
List<ReorderWord> words = const [
  ReorderWord(id: '1', text: 'Hello'),
  ReorderWord(id: '2', text: 'world'),
];

// Inside build(), in a widget with bounded width:
WordReorder(
  words: words,
  onChanged: (newOrder) => setState(() => words = newOrder),
)
```

Each word needs a **unique, stable ID**, including when two words have the same text. `onChanged` receives an immutable list whenever the order changes during a drag or an accessibility action. The parent may also replace or reorder `words` explicitly.

## Behavior

- Dragged tiles follow the pointer directly; other tiles animate to their new positions.
- Words wrap to the actual available width and reflow when it changes.
- Supports diagonal and cross-row dragging, RTL layouts, screen-reader custom move actions, and drag cancellation.
- `enabled`, spacing, padding, tile color, text style, and animation duration are configurable.
- The widget handles presentation and reordering only. Provide your own sentence, answer checking, persistence, and progress UI.

`example/lib/main.dart` contains a small example. To run it as an app, create the desired Flutter platform scaffolding inside `example/` with `flutter create .`, then run `flutter run` from that directory.

## Development

```sh
flutter pub get
flutter analyze
flutter test
```
