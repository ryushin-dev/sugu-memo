import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'memo_book.dart';

/// 下向きにこの距離だけなぞったら、キーボードを閉じる。
const _dismissDistance = 48.0;

/// 1 ページ分の紙。全面が入力欄になっている。
class MemoCard extends StatefulWidget {
  const MemoCard({
    super.key,
    required this.memo,
    required this.showTip,
    required this.onChanged,
  });

  final Memo memo;

  /// 空のページに、新しいページの作り方を添えるか。
  final bool showTip;
  final VoidCallback onChanged;

  @override
  State<MemoCard> createState() => _MemoCardState();
}

class _MemoCardState extends State<MemoCard> {
  double _pulled = 0;

  /// 指を下へ動かした分を足していき、十分なぞったらキーボードを閉じる。
  void _pull(double? delta) {
    _pulled = math.max(0, _pulled + (delta ?? 0));
    if (_pulled > _dismissDistance) widget.memo.focusNode.unfocus();
  }

  bool _onScroll(ScrollNotification notification) {
    switch (notification) {
      case ScrollStartNotification():
        _pulled = 0;
      case ScrollUpdateNotification(:final dragDetails?):
      case OverscrollNotification(:final dragDetails?):
        _pull(dragDetails.primaryDelta);
    }
    // ページ送りの検知に、入力欄の縦スクロールを混ぜない。
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final faint = colors.onSurfaceVariant.withValues(alpha: 0.75);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.3 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 入力欄がスクロールとして扱うのは文字のある範囲だけ。余白はここで受け取る。
            GestureDetector(
              excludeFromSemantics: true,
              onVerticalDragStart: (_) => _pulled = 0,
              onVerticalDragUpdate: (details) => _pull(details.primaryDelta),
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: TextField(
                  controller: widget.memo.controller,
                  focusNode: widget.memo.focusNode,
                  onChanged: (_) => widget.onChanged(),
                  // ツールバーなどに触れてもキーボードを閉じない(Web の既定では閉じる)。
                  onTapOutside: (_) {},
                  expands: true,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  // 1 画面に収まるメモでも、文字の上をなぞってキーボードを閉じられるようにする。
                  scrollPhysics: const AlwaysScrollableScrollPhysics(),
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.7,
                    color: colors.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: 'ここにメモ',
                    hintStyle: TextStyle(color: faint),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  ),
                ),
              ),
            ),
            if (widget.showTip) _SwipeTip(memo: widget.memo, color: faint),
          ],
        ),
      ),
    );
  }
}

/// 書き始めるまでの間、紙の下端に出す小さな案内。
class _SwipeTip extends StatelessWidget {
  const _SwipeTip({required this.memo, required this.color});

  final Memo memo;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 狭いときや文字が大きいときは、ヒント文と重なるので出さない。
          final needed = MediaQuery.textScalerOf(context).scale(13) * 11;
          if (constraints.maxHeight < needed) return const SizedBox.shrink();
          return ListenableBuilder(
            listenable: memo.controller,
            builder: (context, child) => AnimatedOpacity(
              opacity: memo.text.isEmpty ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: child,
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: Text(
                  '書いたら左へスワイプ。\n次の新しいページがめくれます',
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, height: 1.6, color: color),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
