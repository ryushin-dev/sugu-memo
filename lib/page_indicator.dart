import 'package:material_ui/material_ui.dart';

/// ピルの下端から、数字の行までの高さと、行の高さ。
const _bottom = 10.0;
const _rowHeight = 14.0;

/// 現在のページ位置。「1 / 3」の形で、選んだテーマカラーで示す。
///
/// 渡された高さの下寄りに小さく出し、触れる範囲は全面にする。
class PageIndicator extends StatelessWidget {
  const PageIndicator({
    super.key,
    required this.current,
    required this.length,
    required this.onTurn,
  });

  /// 表示中のページ。
  final int current;

  /// 末尾の空ページを含むページ数。
  final int length;

  /// 左半分・右半分のタップで、前後のページへ移動する。
  final ValueChanged<int> onTurn;

  @override
  Widget build(BuildContext context) {
    final onNewPage = current == length - 1;
    // まだ開いていない末尾の「新しいページ」は数えない。
    final total = onNewPage ? length : length - 1;
    final next = onNewPage ? null : () => onTurn(current + 1);
    final previous = current == 0 ? null : () => onTurn(current - 1);

    return Semantics(
      container: true,
      label: 'ページ',
      value: '${current + 1} / $total',
      increasedValue: next == null
          ? null
          : current + 1 == total
          ? '新しいページ'
          : '${current + 2} / $total',
      decreasedValue: previous == null ? null : '$current / $total',
      onIncrease: next,
      onDecrease: previous,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) =>
              details.localPosition.dx < constraints.maxWidth / 2
              ? previous?.call()
              : next?.call(),
          child: Container(
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.fromLTRB(4, 0, 4, _bottom),
            child: SizedBox(
              height: _rowHeight,
              // ページが多いときや大きな文字でも、ボタンの間に収める。
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${current + 1} / $total',
                  style: TextStyle(
                    fontSize: 11,
                    height: 14 / 11,
                    letterSpacing: 0.66,
                    color: Theme.of(context).colorScheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
