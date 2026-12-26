import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 指を置いた位置からこの距離だけ上へなぞって離すと、ページの削除に進む。
const swipeDeleteDistance = 60.0;

/// 距離が足りなくても、この速さで払い上げれば削除に進む(px/秒)。
const _flingVelocity = 700.0;

/// 触れただけの小さな揺れを、払い上げと取り違えないための最低限の距離。
const _flingDistance = 24.0;

/// 紙が持ち上がる高さの上限。近づくほど動きが重くなる。
const _maxLift = 64.0;

const _snapBackDuration = Duration(milliseconds: 260);

/// 上へ [distance] だけなぞり、上向きの速さ [velocity] で離したら削除に進むか。
///
/// 十分なぞっていても、下へ払って離したときはやめたとみなす。
bool shouldDeleteOnRelease({
  required double distance,
  required double velocity,
}) {
  if (velocity <= -_flingVelocity) return false;
  return distance >= swipeDeleteDistance ||
      (distance >= _flingDistance && velocity >= _flingVelocity);
}

/// 上へ [distance] だけなぞったときに、紙を持ち上げる高さ。
double liftFor(double distance) {
  // なぞり始めと判定されるまでの分を除き、動き出しで紙が跳ねないようにする。
  final pulled = math.max(0.0, distance - kTouchSlop);
  return _maxLift * (1 - math.exp(-pulled / 48));
}

/// 上へなぞる動きを受け取る、ピルとそのまわりの帯。タップは [child] に届く。
class SwipeDeleteStrip extends StatefulWidget {
  const SwipeDeleteStrip({
    super.key,
    required this.distance,
    required this.canStart,
    required this.onDelete,
    required this.child,
  });

  /// 上へなぞった距離。離して削除に進まなければ、ここで 0 まで戻す。
  final AnimationController distance;

  /// いま開いているページを、なぞって削除できるか。
  final ValueGetter<bool> canStart;

  /// 削除に進むときに呼ぶ。[distance] を戻すのは呼ばれた側が行う。
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<SwipeDeleteStrip> createState() => _SwipeDeleteStripState();
}

class _SwipeDeleteStripState extends State<SwipeDeleteStrip> {
  bool _active = false;

  /// 上へなぞった距離。下へ行き過ぎた分も、戻すときのために数えておく。
  double _dragged = 0;

  void _onStart(DragStartDetails details) {
    _dragged = 0;
    _active = widget.canStart();
    if (_active) widget.distance.value = 0;
  }

  void _onUpdate(DragUpdateDetails details) {
    if (!_active) return;
    final wasReady = _dragged >= swipeDeleteDistance;
    _dragged -= details.primaryDelta!;
    widget.distance.value = math.max(0, _dragged);
    // 離せば削除に進むところまで来たことを、指先にも伝える。
    if (!wasReady && _dragged >= swipeDeleteDistance) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  void _onEnd(DragEndDetails details) {
    if (!_active) return;
    _active = false;
    if (shouldDeleteOnRelease(
      distance: _dragged,
      velocity: -details.primaryVelocity!,
    )) {
      widget.onDelete();
    } else {
      snapBack(widget.distance);
    }
  }

  void _onCancel() {
    if (!_active) return;
    _active = false;
    snapBack(widget.distance);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // 読み上げ中は、ツールバーの削除ボタンを使える。
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: _onStart,
      onVerticalDragUpdate: _onUpdate,
      onVerticalDragEnd: _onEnd,
      onVerticalDragCancel: _onCancel,
      child: widget.child,
    );
  }
}

/// 持ち上げた紙を元の位置へ戻す。
void snapBack(AnimationController distance) {
  distance.animateTo(
    0,
    duration: _snapBackDuration,
    curve: Curves.easeOutCubic,
  );
}

/// 持ち上げた紙の下からのぞく、削除の案内。
class SwipeDeleteHint extends StatelessWidget {
  const SwipeDeleteHint({super.key, required this.distance});

  final Animation<double> distance;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: distance,
          builder: (context, _) {
            final lift = liftFor(distance.value);
            if (lift == 0) return const SizedBox.shrink();
            final ready = distance.value >= swipeDeleteDistance;
            final color = ready ? colors.error : colors.onSurfaceVariant;
            return Opacity(
              opacity: (lift / liftFor(swipeDeleteDistance)).clamp(0.0, 1.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(CupertinoIcons.trash, size: 15, color: color),
                  const SizedBox(width: 6),
                  Text(
                    ready ? '離して削除' : '上へスワイプで削除',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      letterSpacing: 0.4,
                      color: color,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 本文のうち、文字のある最初の行。空のページなら空文字。
String firstLineOf(String text) {
  final body = text.trimLeft();
  final end = body.indexOf('\n');
  return (end < 0 ? body : body.substring(0, end)).trimRight();
}

/// [text] のページを削除してよいか確かめる。
Future<bool> confirmDelete(BuildContext context, String text) async {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: dark ? 0.56 : 0.32),
    builder: (context) => _ConfirmDialog(snippet: firstLineOf(text)),
  );
  return confirmed ?? false;
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.snippet});

  final String snippet;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    ButtonStyle button(Color color, FontWeight weight) => TextButton.styleFrom(
      foregroundColor: color,
      minimumSize: const Size(72, 48),
      textStyle: TextStyle(fontSize: 15, fontWeight: weight),
    );
    return AlertDialog(
      backgroundColor: colors.surfaceContainerLowest,
      elevation: 0,
      // 低い画面や大きな文字でも、ボタンまでたどり着けるようにする。
      scrollable: true,
      insetPadding: const EdgeInsets.all(28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: colors.brightness == Brightness.dark
            ? BorderSide(color: colors.outlineVariant)
            : BorderSide.none,
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
      title: const Text('このページを削除しますか？'),
      titleTextStyle: TextStyle(
        fontSize: 17,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
      content: Text(
        snippet.isEmpty ? '空白のページ' : snippet,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          height: 1.6,
          color: colors.onSurfaceVariant,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      actions: [
        TextButton(
          style: button(colors.onSurfaceVariant, FontWeight.w400),
          onPressed: () => Navigator.pop(context, false),
          child: const Text('キャンセル'),
        ),
        TextButton(
          style: button(colors.error, FontWeight.w600),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('削除'),
        ),
      ],
    );
  }
}
