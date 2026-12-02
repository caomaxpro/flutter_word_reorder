import 'package:flutter/material.dart';
import 'package:flutter_word_reorder/flutter_word_reorder.dart';

void main() => runApp(const MaterialApp(home: ExampleScreen()));

class ExampleScreen extends StatefulWidget {
  const ExampleScreen({super.key});

  @override
  State<ExampleScreen> createState() => _ExampleScreenState();
}

class _ExampleScreenState extends State<ExampleScreen> {
  List<ReorderWord> words = const [
    ReorderWord(id: '0', text: 'Flutter'),
    ReorderWord(id: '1', text: 'makes'),
    ReorderWord(id: '2', text: 'building'),
    ReorderWord(id: '3', text: 'beautiful'),
    ReorderWord(id: '4', text: 'apps'),
    ReorderWord(id: '5', text: 'fun'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Word reorder')),
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: WordReorder(
        words: words,
        onChanged: (value) => setState(() => words = value),
      ),
    ),
  );
}
