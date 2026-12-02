import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_word_reorder/flutter_word_reorder.dart';

const words = [
  ReorderWord(id: 'a', text: 'Flutter'),
  ReorderWord(id: 'b', text: 'makes'),
  ReorderWord(id: 'c', text: 'beautiful'),
  ReorderWord(id: 'd', text: 'apps'),
];

Finder tile(String id) => find.byKey(ValueKey('word-$id'));

void main() {
  testWidgets('dragging diagonally across tiles updates order', (tester) async {
    var latest = words;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 500,
              child: WordReorder(
                words: words,
                animationDuration: Duration.zero,
                onChanged: (value) => latest = value,
              ),
            ),
          ),
        ),
      ),
    );
    final start = tester.getCenter(tile('a'));
    final end = tester.getCenter(tile('c')) + const Offset(50, 4);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(25, 2));
    await tester.pump();
    await gesture.moveTo(end);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(latest.map((word) => word.id), ['b', 'c', 'a', 'd']);
    expect(find.byKey(const ValueKey('dragged-word')), findsNothing);
  });

  testWidgets('reflows at the actual available width', (tester) async {
    Widget board(double width) => MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: WordReorder(
              words: words,
              animationDuration: Duration.zero,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(board(180));
    await tester.pump();
    final narrowY = tester.getTopLeft(tile('d')).dy;
    await tester.pumpWidget(board(600));
    await tester.pump();
    expect(tester.getTopLeft(tile('d')).dy, lessThan(narrowY));
  });

  testWidgets('external changes and duplicate labels retain unique identity', (
    tester,
  ) async {
    const duplicate = [
      ReorderWord(id: '1', text: 'the'),
      ReorderWord(id: '2', text: 'the'),
    ];
    Widget board(List<ReorderWord> list) => MaterialApp(
      home: Scaffold(
        body: WordReorder(
          words: list,
          animationDuration: Duration.zero,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpWidget(board(duplicate));
    final first = tester.getTopLeft(tile('1')).dx;
    await tester.pumpWidget(board(duplicate.reversed.toList()));
    await tester.pump();
    expect(tester.getTopLeft(tile('1')).dx, greaterThan(first));
    expect(find.text('the'), findsNWidgets(2));
  });

  testWidgets('disabled tiles do not initiate drag', (tester) async {
    var changed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WordReorder(
            words: words,
            enabled: false,
            onChanged: (_) => changed = true,
          ),
        ),
      ),
    );
    await tester.drag(tile('a'), const Offset(200, 20));
    await tester.pump();
    expect(changed, isFalse);
    expect(find.byKey(const ValueKey('dragged-word')), findsNothing);
  });

  testWidgets('a small drag does not jump across the next word', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 500,
              child: WordReorder(
                words: words,
                animationDuration: Duration.zero,
                onChanged: (_) => calls++,
              ),
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(tile('a')));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(3, 1));
    await tester.pump();
    expect(calls, 0);
    await gesture.cancel();
    await tester.pump();
    expect(find.byKey(const ValueKey('dragged-word')), findsNothing);
  });

  testWidgets('dragging to another row reorders and parent can echo changes', (
    tester,
  ) async {
    var order = List<ReorderWord>.of(words);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 190,
              child: StatefulBuilder(
                builder: (context, update) => WordReorder(
                  words: order,
                  animationDuration: Duration.zero,
                  onChanged: (value) => update(() => order = value),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getCenter(tile('d')).dy,
      greaterThan(tester.getCenter(tile('a')).dy),
    );
    final destination = tester.getCenter(tile('d')) + const Offset(35, 0);
    final gesture = await tester.startGesture(tester.getCenter(tile('a')));
    await gesture.moveBy(const Offset(22, 2));
    await tester.pump();
    await gesture.moveTo(destination);
    await tester.pump();
    expect(find.byKey(const ValueKey('dragged-word')), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(order.first.id, isNot('a'));
    expect(order.map((word) => word.id).toSet(), {'a', 'b', 'c', 'd'});
  });

  testWidgets('RTL lays out words from right to left', (tester) async {
    var order = words;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: WordReorder(
              words: words,
              animationDuration: Duration.zero,
              onChanged: (value) => order = value,
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getCenter(tile('a')).dx,
      greaterThan(tester.getCenter(tile('b')).dx),
    );
    final destination = tester.getCenter(tile('c')) - const Offset(50, -4);
    final gesture = await tester.startGesture(tester.getCenter(tile('a')));
    await gesture.moveBy(const Offset(-25, 2));
    await tester.pump();
    await gesture.moveTo(destination);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(order.map((word) => word.id), ['b', 'c', 'a', 'd']);
  });
}
