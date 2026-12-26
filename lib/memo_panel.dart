import 'package:material_ui/material_ui.dart';

/// ピルの高さ。文字を大きくする設定でも変わらない。
const pillHeight = 44.0;

/// ピルのまわりの余白。ここも、上へなぞって削除する範囲に含める。
const pillMargin = EdgeInsets.fromLTRB(12, 4, 12, 8);

/// 画面の下端で、ピルとその余白が占める高さ。
final dockHeight = pillHeight + pillMargin.vertical;

/// 広い画面では、ピルを横に伸ばしきらない。
const maxPillWidth = 440.0;

/// 本文の上に浮かべる、細いピル型の操作パネル。
///
/// 縁は描かず、紙とのわずかな色の差と小さな影だけで浮かせる。文字の入力や
/// スクロールのたびに描き直すことになるので、背景はぼかさない。
class MemoPanel extends StatelessWidget {
  const MemoPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: dark ? colors.outlineVariant : colors.surface,
          shape: const StadiumBorder(),
          shadows: [
            BoxShadow(
              color: dark ? const Color(0x40000000) : const Color(0x245C4522),
              blurRadius: 8,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(height: pillHeight, child: child),
        ),
      ),
    );
  }
}
