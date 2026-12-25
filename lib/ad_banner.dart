import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

// TODO: リリース前に本番の広告ユニット ID へ差し替える(以下は Google 公式のテスト用 ID)。
// アプリ ID は ios/Runner/Info.plist と
// android/app/src/main/AndroidManifest.xml にあり、同様に差し替えが必要。
const _iosBannerUnitId = 'ca-app-pub-3940256099942544/2934735716';
const _androidBannerUnitId = 'ca-app-pub-3940256099942544/6300978111';

/// バナー広告。読み込みに成功したときだけ高さを確保する。
///
/// 読み込み前・失敗時・非対応プラットフォームでは何も表示しない。
class AdBanner extends StatefulWidget {
  const AdBanner({super.key});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isIOS || Platform.isAndroid) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await MobileAds.instance.initialize();
      if (!mounted) return;
      final ad = BannerAd(
        size: AdSize.banner,
        adUnitId: Platform.isIOS ? _iosBannerUnitId : _androidBannerUnitId,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, error) {
            debugPrint('Banner failed to load: $error');
            // 自動更新の失敗でも呼ばれ得るため、表示を外してから破棄する。
            if (!identical(_ad, ad)) return;
            _ad = null;
            if (mounted) setState(() => _loaded = false);
            unawaited(ad.dispose());
          },
        ),
      );
      _ad = ad;
      await ad.load();
    } catch (error) {
      // 広告の不具合でメモ機能を止めない。
      debugPrint('Banner unavailable: $error');
    }
  }

  @override
  void dispose() {
    final ad = _ad;
    _ad = null;
    if (ad != null) unawaited(ad.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
