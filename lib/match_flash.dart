import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// 検索で開いたページの、一致した箇所。
class MatchHighlight {
  const MatchHighlight(this.text, this.ranges);

  /// 検索したときの本文。書き換えられたら位置が合わなくなるので、印を出さない。
  final String text;
  final List<TextRange> ranges;
}

/// 印をつける数の上限。1 文字の検索語が長いメモに大量に当たっても重くしない。
const _maxMarks = 200;

/// 同じ行で隣り合う範囲をつなげる。
///
/// 使われるフォントが途中で変わると範囲が分かれ、そのまま塗ると継ぎ目が見える。
List<Rect> joinBoxes(List<TextBox> boxes) {
  final joined = <Rect>[];
  for (final box in boxes) {
    final rect = box.toRect();
    if (joined.isNotEmpty) {
      final last = joined.last;
      final sameLine =
          rect.center.dy > last.top && rect.center.dy < last.bottom;
      if (sameLine &&
          rect.left <= last.right + 1 &&
          rect.right >= last.left - 1) {
        joined.last = last.expandToInclude(rect);
        continue;
      }
    }
    joined.add(rect);
  }
  return joined;
}

/// 文字の後ろに、マーカーのような印を描く。
///
/// 入力欄の書式は変えず、文字の位置だけを借りて背面に描く。そのため、入力や変換、
/// カーソルには影響しない。
class MatchFlashPainter extends CustomPainter {
  MatchFlashPainter({
    required this.highlight,
    required this.controller,
    required this.opacity,
    required this.color,
    required this.findEditable,
    required ScrollController scrollController,
  }) : super(repaint: Listenable.merge([opacity, scrollController]));

  final MatchHighlight? highlight;
  final TextEditingController controller;
  final Animation<double> opacity;
  final Color color;

  /// 入力欄の文字を描いている部品と、この層から見たその位置を返す。
  final (RenderEditable, Offset)? Function() findEditable;

  @override
  void paint(Canvas canvas, Size size) {
    final highlight = this.highlight;
    if (highlight == null ||
        opacity.value == 0 ||
        controller.text != highlight.text) {
      return;
    }
    final found = findEditable();
    if (found == null) return;
    final (editable, offset) = found;
    final paint = Paint()
      ..color = color.withValues(alpha: color.a * opacity.value);
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..clipRect((Offset.zero & editable.size).inflate(3));
    for (final range in highlight.ranges.take(_maxMarks)) {
      final boxes = editable.getBoxesForSelection(
        TextSelection(baseOffset: range.start, extentOffset: range.end),
      );
      for (final rect in joinBoxes(boxes)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(1), const Radius.circular(4)),
          paint,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MatchFlashPainter old) =>
      highlight != old.highlight ||
      controller != old.controller ||
      color != old.color;
}
