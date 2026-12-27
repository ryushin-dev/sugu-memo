import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 広告の出し方。
enum AdMode { personalized, nonPersonalized }

/// トラッキングの許可(iOS の ATT)の状態。
enum TrackingPermission {
  undecided,
  denied,
  granted,

  /// 許可のしくみがない(iOS 以外)。
  unsupported,
}

/// 同意の SDK を呼び出す窓口。Web とテスト環境にはない。
abstract interface class ConsentPlatform {
  /// 同意が必要な地域かなどの情報を更新する(UMP)。起動ごとに 1 回呼ぶ。
  Future<void> update();

  /// 同意が必要で、まだ得られていないか。
  Future<bool> isFormRequired();

  /// 同意画面を読み込み、表示するための関数を返す。
  Future<Future<void> Function()> loadForm();

  /// 広告をリクエストしてよいか。
  Future<bool> canRequestAds();

  /// 同意をあとから変える入口を、アプリの中に置く必要があるか。
  Future<bool> isPrivacyOptionsRequired();

  Future<void> showPrivacyOptions();

  Future<TrackingPermission> trackingPermission();

  Future<TrackingPermission> requestTracking();
}

/// 広告の同意の流れ。UMP の同意画面、ATT の許可の順に求める。
///
/// 通信や画面の準備は裏で済ませ、[needsPrompt] が true になっても、呼び出し側が
/// [prompt] を呼ぶまでは何も表示しない。失敗してもメモ機能には影響させない。
class AdConsent extends ChangeNotifier {
  AdConsent(this._platform);

  final ConsentPlatform? _platform;

  bool _prepared = false;
  bool _disposed = false;
  Future<void> Function()? _showForm;

  /// 広告の出し方。リクエストしてよいと決まるまでは null。
  AdMode? get mode => _mode;
  AdMode? _mode;

  /// 利用者に尋ねることが残っているか。
  bool get needsPrompt => _needsPrompt;
  bool _needsPrompt = false;

  /// 設定に、同意を変える項目を出すか。
  bool get privacyOptionsRequired => _privacyOptionsRequired;
  bool _privacyOptionsRequired = false;

  /// 画面を出さずに準備する。前回までに答えが出ていれば、通信を待たずに [mode] を決める。
  Future<void> prepare() async {
    final platform = _platform;
    if (platform == null || _prepared) return;
    _prepared = true;

    // canRequestAds は、更新を呼び始めてからでないと前回の結果を返さない。
    final updating = _guard('Consent update', platform.update);
    final tracking = await _guard('ATT status', platform.trackingPermission);
    final askTracking = tracking == TrackingPermission.undecided;
    if (!askTracking) await _refresh();
    await updating;

    final formRequired =
        await _guard('Consent status', platform.isFormRequired) ?? false;
    if (formRequired) {
      _showForm = await _guard('Consent form', platform.loadForm);
    }
    // 同意画面を出せなかったときは、順序を守るため ATT も次の起動に回す。
    _needsPrompt = formRequired ? _showForm != null : askTracking;
    await _refresh(allowAds: !_needsPrompt);
  }

  /// 残っている確認を表示する。入力のじゃまにならないときに呼ぶ。
  Future<void> prompt() async {
    final platform = _platform;
    if (platform == null || !_needsPrompt) return;
    _needsPrompt = false;

    final showForm = _showForm;
    _showForm = null;
    if (showForm != null) await _guard('Consent form', showForm);
    final formRequired =
        await _guard('Consent status', platform.isFormRequired) ?? false;
    if (!formRequired &&
        await _guard('ATT status', platform.trackingPermission) ==
            TrackingPermission.undecided) {
      await _guard('ATT request', platform.requestTracking);
    }
    await _refresh();
  }

  /// 同意を変える画面を開く。
  Future<void> showPrivacyOptions() async {
    final platform = _platform;
    if (platform == null) return;
    await _guard('Privacy options', platform.showPrivacyOptions);
    await _refresh();
  }

  Future<void> _refresh({bool allowAds = true}) async {
    final platform = _platform!;
    _privacyOptionsRequired =
        await _guard('Privacy options', platform.isPrivacyOptionsRequired) ??
        false;
    if (allowAds) {
      final allowed =
          await _guard('Consent status', platform.canRequestAds) ?? false;
      final tracking = await _guard('ATT status', platform.trackingPermission);
      _mode = !allowed
          ? null
          : switch (tracking) {
              TrackingPermission.granted ||
              TrackingPermission.unsupported => AdMode.personalized,
              // 分からないときも、控えめなほうに倒す。
              _ => AdMode.nonPersonalized,
            };
    }
    if (!_disposed) notifyListeners();
  }

  Future<T?> _guard<T>(String label, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      debugPrint('$label failed: $error');
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// キーボードを閉じてから、確認を出すまでの待ち時間。
///
/// 起動直後の、キーボードが開くまでの間に出してしまうのも防ぐ。
const consentPromptDelay = Duration(milliseconds: 1500);

/// 広告を包み、書いていないときを見計らって同意の確認を出す。
///
/// 広告が見えている(キーボードが閉じている)状態が、[consentPromptDelay] の間続いた
/// ときだけ出す。検索や設定などを開いている間は出さない。
class ConsentPrompter extends StatefulWidget {
  const ConsentPrompter({
    super.key,
    required this.consent,
    required this.child,
  });

  final AdConsent consent;
  final Widget child;

  @override
  State<ConsentPrompter> createState() => _ConsentPrompterState();
}

class _ConsentPrompterState extends State<ConsentPrompter> {
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _idle = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _schedule());
    HardwareKeyboard.instance.addHandler(_onKey);
    widget.consent.addListener(_schedule);
    // 最初の表示を待たせないよう、描き終えてから始める。
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(widget.consent.prepare()),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _idle = Visibility.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    _schedule();
  }

  /// 外付けキーボードでは画面のキーボードが出ないため、打っている間は待つ。
  bool _onKey(KeyEvent event) {
    if (_timer != null) _schedule();
    return false;
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    final state = WidgetsBinding.instance.lifecycleState;
    final active = state == null || state == AppLifecycleState.resumed;
    if (!_idle || !active || !widget.consent.needsPrompt) return;
    _timer = Timer(consentPromptDelay, () {
      _timer = null;
      unawaited(widget.consent.prompt());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.consent.removeListener(_schedule);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
