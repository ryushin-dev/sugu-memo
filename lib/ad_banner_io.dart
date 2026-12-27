import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_consent.dart';
import 'ad_consent_io.dart';

// アプリ ID は ios/Runner/Info.plist と
// android/app/src/main/AndroidManifest.xml にある。
const _iosBannerUnitId = 'ca-app-pub-8572237347685622/5322923796';

// 以下は Google 公式のテスト用 ID。
const _iosTestBannerUnitId = 'ca-app-pub-3940256099942544/2934735716';
// TODO: Android 版を公開する前に、AdMob に登録して本番の ID へ差し替える。
const _androidTestBannerUnitId = 'ca-app-pub-3940256099942544/6300978111';

/// バナーの広告ユニット ID。開発中に本番の広告を表示しないよう、デバッグではテスト用にする。
String bannerUnitId({required bool isIOS, bool debug = kDebugMode}) {
  if (!isIOS) return _androidTestBannerUnitId;
  return debug ? _iosTestBannerUnitId : _iosBannerUnitId;
}

/// パーソナライズしない指定は、許可がないときだけ付ける。
AdRequest adRequestFor(AdMode mode) =>
    AdRequest(nonPersonalizedAds: mode == AdMode.nonPersonalized ? true : null);

/// 同意の SDK。使えないプラットフォーム(テスト環境など)では null。
ConsentPlatform? createConsentPlatform() =>
    Platform.isIOS || Platform.isAndroid ? const MobileConsentPlatform() : null;

/// バナー広告。読み込みに成功したときだけ高さを確保する。
///
/// 同意の確認が済み、広告をリクエストしてよいと決まってから読み込む。
/// 読み込み前・失敗時・非対応プラットフォームでは何も表示しない。
class AdBanner extends StatefulWidget {
  const AdBanner({super.key, required this.consent});

  final AdConsent consent;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    widget.consent.addListener(_onConsent);
    _onConsent();
  }

  void _onConsent() {
    final mode = widget.consent.mode;
    if (_started || mode == null) return;
    _started = true;
    unawaited(_load(mode));
  }

  Future<void> _load(AdMode mode) async {
    try {
      await MobileAds.instance.initialize();
      if (!mounted) return;
      final ad = BannerAd(
        size: AdSize.banner,
        adUnitId: bannerUnitId(isIOS: Platform.isIOS),
        request: adRequestFor(mode),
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
    widget.consent.removeListener(_onConsent);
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
