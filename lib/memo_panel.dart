import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// ピルの高さ。文字を大きくする設定でも変わらない。
const pillHeight = 52.0;

/// ピルの上下の余白。ここも、上へなぞって削除する範囲に含める。
const _marginTop = 4.0;
const _marginBottom = 14.0;

/// 画面の幅が [width] のときの、ピルのまわりの余白。
///
/// 狭い画面では、ボタンを並べる幅を優先して左右を詰める。
EdgeInsets pillMarginFor(double width) {
  final side = isNarrow(width) ? 12.0 : 20.0;
  return EdgeInsets.fromLTRB(side, _marginTop, side, _marginBottom);
}

/// 画面の下端で、ピルとその余白が占める高さ。
const dockHeight = _marginTop + pillHeight + _marginBottom;

/// 広い画面では、ピルを横に伸ばしきらない。
const maxPillWidth = 440.0;

/// 本文の上に置く、細いピル型の操作パネル。
///
/// 縁も影もつけず、紙より少し濃い色だけで見分ける。文字の入力や
/// スクロールのたびに描き直すことになるので、背景はぼかさない。
class MemoPanel extends StatelessWidget {
  const MemoPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: panelDecoration(Theme.of(context).colorScheme),
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(height: pillHeight, child: child),
        ),
      ),
    );
  }
}
