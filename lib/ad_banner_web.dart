import 'package:material_ui/material_ui.dart';

/// Web プレビュー用のバナー広告の代替。実際の広告は表示しない。
///
/// 下部の広告領域を含むレイアウトを確認できるよう、常にバナーと同じ高さを確保する。
class AdBanner extends StatelessWidget {
  const AdBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      height: 50,
      color: colors.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Text(
        '広告エリア（Webプレビューでは表示されません）',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
      ),
    );
  }
}
