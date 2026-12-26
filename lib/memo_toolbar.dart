import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'memo_panel.dart';

/// ピルの両端の丸みに、端のボタンが寄りすぎないようにする余白。
const _endPadding = 4.0;

/// ボタンの幅。幅の狭い画面では、中央の表示を残すために詰める。
const _maxButtonWidth = 44.0;
const _minButtonWidth = 40.0;

/// 中央の表示のために残しておきたい幅。
const _minCenterWidth = 72.0;

/// ピルに収める 1 段のツールバー。中央に文字数とページ位置を小さく添える。
class MemoToolbar extends StatelessWidget {
  const MemoToolbar({
    super.key,
    required this.controller,
    required this.saved,
    required this.notice,
    required this.position,
    required this.onCopy,
    required this.onDelete,
    required this.onSearch,
    required this.onSettings,
    required this.onNewPage,
    required this.onCloseKeyboard,
  });

  /// 表示中のページの本文。
  final TextEditingController controller;

  /// 保存した直後の間だけ true。
  final bool saved;

  /// 文字数の代わりに短く表示するお知らせ。
  final String? notice;

  /// 中央の全面に敷くページ位置の表示。文字数はこの上半分に重ねる。
  final Widget position;

  final VoidCallback onCopy;

  /// 削除できるページがなければ null。空のページでも削除はできる。
  final VoidCallback? onDelete;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  final VoidCallback onNewPage;

  /// キーボードが閉じていれば null。その間はボタンも出さない。
  final VoidCallback? onCloseKeyboard;

  @override
  Widget build(BuildContext context) {
    final onCloseKeyboard = this.onCloseKeyboard;
    final buttons = onCloseKeyboard == null ? 5 : 6;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _endPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = ((constraints.maxWidth - _minCenterWidth) / buttons)
              .clamp(_minButtonWidth, _maxButtonWidth);
          return IconButtonTheme(
            data: IconButtonThemeData(
              style: IconButtonTheme.of(context).style!.copyWith(
                fixedSize: WidgetStatePropertyAll(Size(width, pillHeight)),
                padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            child: Row(
              children: [
                ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => IconButton(
                    tooltip: 'コピー',
                    onPressed: controller.text.trim().isEmpty ? null : onCopy,
                    icon: const Icon(CupertinoIcons.square_on_square),
                  ),
                ),
                IconButton(
                  tooltip: 'ページを削除',
                  onPressed: onDelete,
                  icon: const Icon(CupertinoIcons.trash),
                ),
                IconButton(
                  tooltip: '検索',
                  onPressed: onSearch,
                  icon: const Icon(CupertinoIcons.search),
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      position,
                      Positioned(
                        left: 2,
                        right: 2,
                        top: 7,
                        height: 18,
                        child: IgnorePointer(
                          child: ListenableBuilder(
                            listenable: controller,
                            builder: (context, _) => _Status(
                              // 改行は数えず、絵文字などは見た目どおり 1 文字と数える。
                              count: controller.text
                                  .replaceAll(RegExp(r'[\r\n]'), '')
                                  .characters
                                  .length,
                              saved: saved,
                              notice: notice,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // 出入りしてもほかのボタンが動かないよう、中央の側に置く。
                if (onCloseKeyboard != null)
                  IconButton(
                    tooltip: 'キーボードを閉じる',
                    onPressed: onCloseKeyboard,
                    icon: const Icon(
                      CupertinoIcons.keyboard_chevron_compact_down,
                    ),
                  ),
                IconButton(
                  tooltip: '設定',
                  onPressed: onSettings,
                  icon: const Icon(CupertinoIcons.gear_alt),
                ),
                IconButton(
                  tooltip: '新しいページ',
                  onPressed: onNewPage,
                  // 唯一の「進む」操作なので、色は足さずに少しだけ濃く大きくする。
                  color: Theme.of(context).colorScheme.onSurface,
                  icon: const Icon(CupertinoIcons.add, size: 23),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 文字数と保存の印。お知らせがあれば、その間だけ入れ替わる。
class _Status extends StatelessWidget {
  const _Status({
    required this.count,
    required this.saved,
    required this.notice,
  });

  final int count;
  final bool saved;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final notice = this.notice;
    final text = Semantics(
      liveRegion: notice != null,
      child: Text(
        notice ?? '$count文字',
        maxLines: 1,
        style: TextStyle(
          fontSize: 11,
          height: 1.3,
          letterSpacing: 0.2,
          color: notice == null ? colors.onSurfaceVariant : colors.onSurface,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
    // 狭い画面や大きな文字でも、途中で切らずに読めるようにする。
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: notice != null
          ? text
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedOpacity(
                  opacity: saved ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.check_rounded,
                    size: 11,
                    color: colors.primary,
                    semanticLabel: saved ? '保存済み' : null,
                  ),
                ),
                const SizedBox(width: 2),
                text,
                // 印の分だけ文字が右へ寄らないよう、同じ幅を空ける。
                const SizedBox(width: 13),
              ],
            ),
    );
  }
}
