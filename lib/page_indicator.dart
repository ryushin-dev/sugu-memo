import 'package:material_ui/material_ui.dart';

/// ドットで表せるページ数の上限。超えたら「3 / 12」形式にする。
const maxDots = 8;

/// ピルの下端から、ドットの並びの中心までの高さ。
const indicatorCenter = 13.0;

const _rowHeight = 14.0;

/// 現在のページ位置。ドットのときは、まだ開いていない末尾の
/// 「新しいページ」を小さな＋で示す。
///
/// 渡された高さの下寄りに小さく出し、触れる範囲は全面にする。
class PageIndicator extends StatelessWidget {
  const PageIndicator({
    super.key,
    required this.current,
    required this.length,
    required this.dotsOpacity,
    required this.onTurn,
  });

  /// 表示中のページ。
  final int current;

  /// 末尾の空ページを含むページ数。
  final int length;

  /// ドットの濃さ。数字は、位置の帯と並べて出したままにする。
  final Animation<double> dotsOpacity;

  /// 左半分・右半分のタップで、前後のページへ移動する。
  final ValueChanged<int> onTurn;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final onNewPage = current == length - 1;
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
            padding: const EdgeInsets.fromLTRB(
              4,
              0,
              4,
              indicatorCenter - _rowHeight / 2,
            ),
            child: FadeTransition(
              opacity: total <= maxDots
                  ? dotsOpacity
                  : kAlwaysCompleteAnimation,
              child: SizedBox(
                height: _rowHeight,
                // ドットが多いときや大きな文字でも、ボタンの間に収める。
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (total <= maxDots)
                        for (var i = 0; i < total; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            width: i == current ? 10 : 4,
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i == current
                                  ? colors.primary
                                  : colors.onSurfaceVariant.withValues(
                                      alpha: 0.3,
                                    ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          )
                      else
                        Text(
                          '${current + 1} / $total',
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.3,
                            letterSpacing: 0.4,
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      if (!onNewPage && total <= maxDots)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Icon(
                            Icons.add_rounded,
                            size: 8,
                            color: colors.onSurfaceVariant.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                    ],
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
