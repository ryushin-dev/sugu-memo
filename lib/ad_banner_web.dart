import 'package:material_ui/material_ui.dart';

import 'ad_consent.dart';

/// Web では広告を出さないので、同意も求めない。
ConsentPlatform? createConsentPlatform() => null;

/// Web プレビュー用のバナー広告の代替。実際の広告は表示しない。
///
/// 下部の広告領域を含むレイアウトを確認できるよう、常にバナーと同じ大きさを確保する。
class AdBanner extends StatelessWidget {
  const AdBanner({super.key, required this.consent});

  /// アプリ版と揃えるために受け取るだけで、使わない。
  final AdConsent consent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 320,
      height: 50,
      color: colors.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Text(
        '広告エリア（Webプレビューでは表示されません）',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          letterSpacing: 0.4,
          color: colors.onSurfaceVariant.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
