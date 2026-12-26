import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'memo_book.dart';

/// 全ページの中で今どこまで来ているかを、0 から 1 で返す。
///
/// [page] はめくっている途中の位置(1.5 なら 2 枚目と 3 枚目の中間)。長いメモでは、
/// ページの中で読み進めた分も細かく足す。末尾の空ページは、開くまで数えない。
double overallPosition(List<Memo> pages, double page) {
  final last = pages.length - 1;
  final at = page.clamp(0.0, last.toDouble());
  final index = at.floor();
  final next = math.min(index + 1, last);
  final from = index + pages[index].seenFraction;
  final to = next + pages[next].seenFraction;
  final position = from + (to - from) * (at - index);
  final total = math.max(last.toDouble(), at + 1);
  return (position / total).clamp(0.0, 1.0);
}

/// めくったりスクロールしたりする間だけ現れる、現在位置の細い帯。
class PositionBar extends StatelessWidget {
  const PositionBar({
    super.key,
    required this.pages,
    required this.current,
    required this.controller,
    required this.opacity,
  });

  final List<Memo> pages;
  final int current;
  final PageController controller;
  final Animation<double> opacity;

  /// 0 から 1 の現在位置。
  double get position => overallPosition(
    pages,
    controller.hasClients && controller.position.hasContentDimensions
        ? controller.page!
        : current.toDouble(),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // 同じ内容をページ位置の表示が読み上げるので、こちらは見た目だけにする。
    return ExcludeSemantics(
      child: IgnorePointer(
        child: FadeTransition(
          opacity: opacity,
          child: RepaintBoundary(
            child: CustomPaint(
              size: const Size(double.infinity, 3),
              painter: _BarPainter(
                position: () => position,
                color: colors.primary,
                track: colors.onSurfaceVariant.withValues(alpha: 0.16),
                repaint: Listenable.merge([
                  controller,
                  pages[current].scrollController,
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.position,
    required this.color,
    required this.track,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final double Function() position;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    void draw(double width, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size(width, size.height), radius),
      Paint()..color = color,
    );
    draw(size.width, track);
    draw(math.max(size.height, size.width * position()), color);
  }

  // ページの増減や配置の変化は、組み立て直されたときに反映する。
  @override
  bool shouldRepaint(_BarPainter old) => true;
}
