import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 横スクロールがこの距離に達したら 1 ページめくる。
const _wheelDistance = 50.0;

/// これだけ途切れたら、次の横スクロールを別の動きとみなす。
const _wheelGap = Duration(milliseconds: 150);

/// 入力欄の上でも確実にページをめくれるようにする、透明な層。
///
/// 入力欄にはカーソルを動かす横ドラッグがあり、Android では素早くなぞると
/// [PageView] より先に反応してしまう。上に重ねたこの層は先に指の動きを受け取れる
/// ので、横になぞる動きだけを引き取って [controller] に渡す。タップ・長押し・
/// 縦スクロールはそのまま [child] に届く。
class PageDragLayer extends StatefulWidget {
  const PageDragLayer({
    super.key,
    required this.controller,
    required this.onWheelTurn,
    required this.child,
  });

  final PageController controller;

  /// 横スクロールでめくるときに、進む向き(1 か -1)を渡して呼ぶ。
  final ValueChanged<int> onWheelTurn;
  final Widget child;

  @override
  State<PageDragLayer> createState() => _PageDragLayerState();
}

class _PageDragLayerState extends State<PageDragLayer> {
  Drag? _drag;

  double _wheel = 0;
  bool _wheelTurned = false;
  Duration _lastWheel = Duration.zero;

  /// ブラウザではトラックパッドの動きが細かい横スクロールとして届き、[PageView] に
  /// 任せると 1 回ごとに元の位置へ戻ってしまう。ひと続きの動きで 1 ページめくる。
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final delta = event.scrollDelta;
    final sideways = HardwareKeyboard.instance.isShiftPressed && delta.dx == 0
        ? delta.dy
        : delta.dx;
    if (sideways == 0 || delta.dy.abs() > sideways.abs()) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (event.timeStamp - _lastWheel > _wheelGap) {
        _wheel = 0;
        _wheelTurned = false;
      }
      _lastWheel = event.timeStamp;
      _wheel += sideways;
      if (_wheelTurned || _wheel.abs() < _wheelDistance) return;
      _wheelTurned = true;
      widget.onWheelTurn(_wheel > 0 ? 1 : -1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final velocityTracker = ScrollConfiguration.of(context)
        .velocityTrackerBuilder(context);
    final gestureSettings = MediaQuery.maybeGestureSettingsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerSignal: _onPointerSignal,
          child: RawGestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            gestures: {
              HorizontalDragGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    HorizontalDragGestureRecognizer
                  >(
                    // マウスのドラッグは文字の選択に、トラックパッドは PageView に任せる。
                    () => HorizontalDragGestureRecognizer(
                      debugOwner: this,
                      supportedDevices: const {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.stylus,
                        PointerDeviceKind.invertedStylus,
                        PointerDeviceKind.unknown,
                      },
                    ),
                    (recognizer) => recognizer
                      ..gestureSettings = gestureSettings
                      ..velocityTrackerBuilder = velocityTracker
                      ..onStart = (details) {
                        _drag = widget.controller.position.drag(
                          details,
                          () => _drag = null,
                        );
                      }
                      ..onUpdate = ((details) => _drag?.update(details))
                      ..onEnd = ((details) => _drag?.end(details))
                      ..onCancel = (() => _drag?.cancel()),
                  ),
            },
          ),
        ),
      ],
    );
  }
}
