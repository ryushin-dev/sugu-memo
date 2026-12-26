import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

/// ページの操作と、文字数・保存状態をまとめたツールバー。
class MemoToolbar extends StatelessWidget {
  const MemoToolbar({
    super.key,
    required this.controller,
    required this.saved,
    required this.notice,
    required this.onCopy,
    required this.onShare,
    required this.onDelete,
    required this.onSearch,
    required this.onNewPage,
  });

  /// 表示中のページの本文。
  final TextEditingController controller;

  /// 保存した直後の間だけ true。
  final bool saved;

  /// 文字数の代わりに短く表示するお知らせ。
  final String? notice;

  final VoidCallback onCopy;

  /// 引数は共有ボタンの位置。iPad の共有シートの表示位置に使う。
  final ValueChanged<Rect?> onShare;
  final VoidCallback onDelete;
  final VoidCallback onSearch;
  final VoidCallback onNewPage;

  @override
  Widget build(BuildContext context) {
    // 幅の狭いスマートフォンでは、文字数やお知らせの場所を残すためにボタンを詰める。
    final narrow = MediaQuery.sizeOf(context).width < 380;
    final buttonWidth = narrow ? 44.0 : 48.0;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 12),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final text = controller.text;
          final blank = text.trim().isEmpty;
          return Row(
            children: [
              SizedBox(
                width: buttonWidth,
                child: IconButton(
                  tooltip: 'コピー',
                  onPressed: blank ? null : onCopy,
                  icon: const Icon(CupertinoIcons.square_on_square),
                ),
              ),
              Builder(
                builder: (context) => SizedBox(
                  width: buttonWidth,
                  child: IconButton(
                    tooltip: '共有',
                    onPressed: blank ? null : () => onShare(_rectOf(context)),
                    icon: const Icon(CupertinoIcons.share),
                  ),
                ),
              ),
              SizedBox(
                width: buttonWidth,
                child: IconButton(
                  tooltip: 'ページを削除',
                  onPressed: blank ? null : onDelete,
                  icon: const Icon(CupertinoIcons.trash),
                ),
              ),
              Expanded(
                child: _Status(
                  // 改行は数えず、絵文字などは見た目どおり 1 文字と数える。
                  count: text
                      .replaceAll(RegExp(r'[\r\n]'), '')
                      .characters
                      .length,
                  saved: saved,
                  notice: notice,
                ),
              ),
              SizedBox(
                width: buttonWidth,
                child: IconButton(
                  tooltip: '検索',
                  onPressed: onSearch,
                  icon: const Icon(CupertinoIcons.search),
                ),
              ),
              SizedBox(
                width: buttonWidth,
                child: IconButton(
                  tooltip: '新しいページ',
                  onPressed: onNewPage,
                  // 唯一の「進む」操作なので、色は足さずに少しだけ濃く大きくする。
                  color: Theme.of(context).colorScheme.onSurface,
                  icon: const Icon(CupertinoIcons.add, size: 23),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static Rect? _rectOf(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  }
}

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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          AnimatedOpacity(
            opacity: saved && notice == null ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              Icons.check_rounded,
              size: 13,
              color: colors.primary,
              semanticLabel: saved ? '保存済み' : null,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Semantics(
              liveRegion: notice != null,
              child: Text(
                notice ?? '$count文字',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.4,
                  color: notice == null
                      ? colors.onSurfaceVariant
                      : colors.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
