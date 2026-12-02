import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// A word with a stable unique [id]. Repeated labels are supported.
@immutable
class ReorderWord {
  const ReorderWord({required this.id, required this.text});

  final String id;
  final String text;
}

/// A wrap-layout word board with direct, real-time drag reordering.
///
/// [words] may be replaced by the parent; its IDs must be unique. Changes are
/// reported as a new immutable list. The widget keeps its own interactive order,
/// so the parent may update its state without interrupting an ongoing drag.
class WordReorder extends StatefulWidget {
  const WordReorder({
    super.key,
    required this.words,
    required this.onChanged,
    this.enabled = true,
    this.spacing = 8,
    this.runSpacing = 8,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.animationDuration = const Duration(milliseconds: 180),
    this.textStyle,
    this.tileColor,
  }) : assert(spacing >= 0),
       assert(runSpacing >= 0);

  final List<ReorderWord> words;
  final ValueChanged<List<ReorderWord>> onChanged;
  final bool enabled;
  final double spacing;
  final double runSpacing;
  final EdgeInsets padding;
  final Duration animationDuration;
  final TextStyle? textStyle;
  final Color? tileColor;

  @override
  State<WordReorder> createState() => _WordReorderState();
}

class _WordReorderState extends State<WordReorder> {
  final _boardKey = GlobalKey();
  late List<ReorderWord> _words;
  late List<String> _inputIds;
  String? _dragId;
  Offset _dragPosition = Offset.zero;
  Offset _grabOffset = Offset.zero;
  final _sizeCache = <String, Size>{};
  final _measuredText = <String, String>{};
  double? _measuredWidth;
  TextStyle? _measuredStyle;
  TextScaler? _measuredScaler;
  TextDirection? _measuredDirection;
  EdgeInsets? _measuredPadding;

  static List<String> _ids(List<ReorderWord> words) =>
      words.map((word) => word.id).toList();

  static bool _sameIds(List<String> a, List<String> b) =>
      a.length == b.length &&
      List.generate(a.length, (i) => i).every((i) => a[i] == b[i]);

  void _checkIds(List<ReorderWord> words) {
    if (_ids(words).toSet().length != words.length) {
      throw ArgumentError('WordReorder requires unique word IDs.');
    }
  }

  @override
  void initState() {
    super.initState();
    _checkIds(widget.words);
    _words = List.of(widget.words);
    _inputIds = _ids(widget.words);
  }

  @override
  void didUpdateWidget(covariant WordReorder oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkIds(widget.words);
    final incoming = _ids(widget.words);
    if (!_sameIds(incoming, _inputIds) ||
        (!identical(widget.words, oldWidget.words) &&
            !_sameIds(incoming, _ids(_words)))) {
      // Keep a drag alive if the parent echoes the order from onChanged.
      if (!_sameIds(incoming, _ids(_words))) {
        _words = List.of(widget.words);
        _dragId = null;
      }
      _inputIds = incoming;
    } else {
      final byId = {for (final word in widget.words) word.id: word};
      _words = [for (final word in _words) byId[word.id] ?? word];
    }
    if (!widget.enabled) _dragId = null;
  }

  Map<String, Rect> _layout(
    List<ReorderWord> words,
    Map<String, Size> sizes,
    double width,
    TextDirection direction,
  ) {
    final result = <String, Rect>{};
    var x = 0.0;
    var y = 0.0;
    var rowHeight = 0.0;
    for (final word in words) {
      final size = sizes[word.id]!;
      if (x > 0 && x + size.width > width) {
        x = 0;
        y += rowHeight + widget.runSpacing;
        rowHeight = 0;
      }
      final left = direction == TextDirection.ltr ? x : width - x - size.width;
      result[word.id] = Rect.fromLTWH(left, y, size.width, size.height);
      x += size.width + widget.spacing;
      rowHeight = math.max(rowHeight, size.height);
    }
    return result;
  }

  Offset? _local(Offset global) {
    final renderObject = _boardKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    return renderObject.globalToLocal(global);
  }

  void _start(ReorderWord word, DragStartDetails details) {
    if (!widget.enabled || _dragId != null) return;
    final pointer = _local(details.globalPosition);
    if (pointer == null) return;
    setState(() {
      _dragId = word.id;
      // Use the tile's rendered position, even while its old animation runs.
      _grabOffset = details.localPosition;
      _dragPosition = pointer - _grabOffset;
    });
  }

  void _update(
    String id,
    DragUpdateDetails details,
    Map<String, Size> sizes,
    double width,
    TextDirection direction,
  ) {
    if (_dragId != id) return;
    final pointer = _local(details.globalPosition);
    if (pointer == null) return;
    final remaining = _words.where((word) => word.id != id).toList();
    // Keep the dragged tile's placeholder in the layout while hit-testing;
    // removing it would shift every target and trigger premature moves.
    final positions = _layout(_words, sizes, width, direction);
    final center =
        pointer -
        _grabOffset +
        Offset(sizes[id]!.width / 2, sizes[id]!.height / 2);
    final index = _insertionIndex(remaining, positions, center, direction);
    final oldIndex = _words.indexWhere((word) => word.id == id);
    final word = _words[oldIndex];
    setState(() {
      _dragPosition = pointer - _grabOffset;
      if (index != oldIndex) {
        remaining.insert(index, word);
        _words = remaining;
      }
    });
    if (index != oldIndex) widget.onChanged(List.unmodifiable(_words));
  }

  int _insertionIndex(
    List<ReorderWord> words,
    Map<String, Rect> positions,
    Offset center,
    TextDirection direction,
  ) {
    if (words.isEmpty) return 0;
    // Select the nearest row, then insert at the first tile midpoint passed.
    final rows = <List<ReorderWord>>[];
    for (final word in words) {
      final rect = positions[word.id]!;
      if (rows.isEmpty ||
          (positions[rows.last.first.id]!.top - rect.top).abs() > 0.1) {
        rows.add([]);
      }
      rows.last.add(word);
    }
    var nearest = rows.first;
    var distance = double.infinity;
    for (final row in rows) {
      final rect = positions[row.first.id]!;
      final next = (center.dy - rect.center.dy).abs();
      if (next < distance) {
        distance = next;
        nearest = row;
      }
    }
    var index = words.indexOf(nearest.first);
    for (final word in nearest) {
      final midpoint = positions[word.id]!.center.dx;
      if (direction == TextDirection.ltr
          ? center.dx < midpoint
          : center.dx > midpoint) {
        return index;
      }
      index++;
    }
    return index;
  }

  void _end() {
    if (_dragId != null) setState(() => _dragId = null);
  }

  void _move(String id, int delta) {
    final index = _words.indexWhere((word) => word.id == id);
    final target = index + delta;
    if (!widget.enabled || index < 0 || target < 0 || target >= _words.length) {
      return;
    }
    setState(() {
      final word = _words.removeAt(index);
      _words.insert(target, word);
    });
    widget.onChanged(List.unmodifiable(_words));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final direction = Directionality.of(context);
    final style = widget.textStyle ?? Theme.of(context).textTheme.labelLarge!;
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || constraints.maxWidth <= 0) {
          return const SizedBox.shrink();
        }
        final width = constraints.maxWidth;
        if (_measuredWidth != width ||
            _measuredStyle != style ||
            _measuredScaler != textScaler ||
            _measuredDirection != direction ||
            _measuredPadding != widget.padding) {
          _sizeCache.clear();
          _measuredText.clear();
          _measuredWidth = width;
          _measuredStyle = style;
          _measuredScaler = textScaler;
          _measuredDirection = direction;
          _measuredPadding = widget.padding;
        }
        final activeIds = _ids(_words).toSet();
        _sizeCache.removeWhere((id, _) => !activeIds.contains(id));
        _measuredText.removeWhere((id, _) => !activeIds.contains(id));
        final sizes = <String, Size>{};
        for (final word in _words) {
          if (_measuredText[word.id] == word.text &&
              _sizeCache.containsKey(word.id)) {
            sizes[word.id] = _sizeCache[word.id]!;
            continue;
          }
          final painter = TextPainter(
            text: TextSpan(text: word.text, style: style),
            textDirection: direction,
            textScaler: textScaler,
            maxLines: 1,
            ellipsis: '…',
          )..layout(maxWidth: math.max(0, width - widget.padding.horizontal));
          sizes[word.id] = Size(
            math.min(width, painter.width + widget.padding.horizontal),
            math.max(48, painter.height + widget.padding.vertical),
          );
          _sizeCache[word.id] = sizes[word.id]!;
          _measuredText[word.id] = word.text;
          painter.dispose();
        }
        final positions = _layout(_words, sizes, width, direction);
        final height = positions.values.fold<double>(
          0,
          (value, rect) => math.max(value, rect.bottom),
        );
        Widget tile(ReorderWord word, {bool dragging = false}) => Material(
          color: widget.tileColor ?? colorScheme.primaryContainer,
          elevation: dragging ? 6 : 0,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: widget.padding,
            child: Center(
              child: Text(
                word.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          ),
        );
        return SizedBox(
          key: _boardKey,
          width: width,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final word in _words)
                AnimatedPositioned(
                  key: ValueKey('word-${word.id}'),
                  duration: widget.animationDuration,
                  curve: Curves.easeOut,
                  left: positions[word.id]!.left,
                  top: positions[word.id]!.top,
                  width: positions[word.id]!.width,
                  height: positions[word.id]!.height,
                  child: Opacity(
                    opacity: _dragId == word.id ? 0.25 : 1,
                    child: Semantics(
                      label: word.text,
                      customSemanticsActions: widget.enabled
                          ? {
                              const CustomSemanticsAction(
                                label: 'Move earlier',
                              ): () =>
                                  _move(word.id, -1),
                              const CustomSemanticsAction(
                                label: 'Move later',
                              ): () =>
                                  _move(word.id, 1),
                            }
                          : null,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (details) => _start(word, details),
                        onPanUpdate: (details) =>
                            _update(word.id, details, sizes, width, direction),
                        onPanEnd: (_) => _end(),
                        onPanCancel: _end,
                        child: tile(word),
                      ),
                    ),
                  ),
                ),
              if (_dragId case final id?)
                Positioned(
                  key: const ValueKey('dragged-word'),
                  left: _dragPosition.dx,
                  top: _dragPosition.dy,
                  width: sizes[id]!.width,
                  height: sizes[id]!.height,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: tile(
                        _words.firstWhere((word) => word.id == id),
                        dragging: true,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
