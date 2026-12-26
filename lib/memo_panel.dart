import 'package:material_ui/material_ui.dart';

import 'page_indicator.dart';

const _toolbarHeight = 48.0;

/// 紙の下端に重ねる操作パネルの高さ。文字を大きくする設定でも変わらない。
const panelHeight = indicatorHeight + _toolbarHeight;

/// 紙の縁からパネルまでの隙間。幅の狭い画面では、操作の場所を優先して詰める。
double panelInsetOf(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 380 ? 4 : 8;

/// 紙の下端に浮かべる半透明のパネル。上がページ位置、下がツールバー。
///
/// 背景はぼかさない。文字の入力やスクロールのたびに、後ろをぼかし直すことになる。
/// 代わりに濃いめの半透明にして、文字の上でもアイコンを読めるようにしている。
class MemoPanel extends StatelessWidget {
  const MemoPanel({
    super.key,
    required this.radius,
    required this.position,
    required this.toolbar,
  });

  final double radius;
  final Widget position;
  final Widget toolbar;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return RepaintBoundary(
      // パネルの隙間に触れても、後ろの本文には届かせない。
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {},
        child: Material(
          // 紙との差が出るよう、明るい画面では台紙の色、暗い画面では縁の色を敷く。
          color: (dark ? colors.outlineVariant : colors.surface).withValues(
            alpha: 0.88,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(
              color: dark
                  ? colors.onSurface.withValues(alpha: 0.08)
                  : colors.outlineVariant.withValues(alpha: 0.8),
            ),
          ),
          child: SizedBox(
            height: panelHeight,
            child: Column(
              children: [
                position,
                SizedBox(height: _toolbarHeight, child: toolbar),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
