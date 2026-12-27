import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 線の太さ。24 四方の座標での値。
const _strokeWidth = 1.3;

/// ツールバーなどに使う、細い線だけのアイコンの絵柄。
///
/// アイコンフォントの線は紙と明朝の本文に対して太いので、ペンで引いたような細さで描く。
enum LineIcons {
  copy(_copy),
  trash(_trash),
  search(_search),
  hideKeyboard(_hideKeyboard),
  gear(_gear),
  plus(_plus);

  const LineIcons(this._build);

  final Path Function() _build;

  static final _paths = <LineIcons, Path>{};

  /// 24 四方の座標で描いた線。一度作ったら使い回す。
  Path get path => _paths[this] ??= _build();
}

/// [LineIcons] を、まわりの [IconTheme] の色と大きさで描く。
class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key, this.size, this.color});

  final LineIcons icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size!),
      painter: _LinePainter(icon, color ?? theme.color!),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.icon, this.color);

  final LineIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24, size.height / 24)
      ..drawPath(
        icon.path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = _strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      icon != old.icon || color != old.color;
}

RRect _box(double left, double top, double width, double height, double r) =>
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height),
      Radius.circular(r),
    );

Path _copy() => Path()
  ..addRRect(_box(8.5, 8.5, 12, 12, 2.6))
  ..moveTo(5.6, 15.5)
  ..arcToPoint(const Offset(3.5, 13.4), radius: const Radius.circular(2.1))
  ..lineTo(3.5, 6.1)
  ..arcToPoint(const Offset(6.1, 3.5), radius: const Radius.circular(2.6))
  ..lineTo(13.4, 3.5)
  ..arcToPoint(const Offset(15.5, 5.6), radius: const Radius.circular(2.1));

Path _trash() => Path()
  ..moveTo(4, 6.3)
  ..lineTo(20, 6.3)
  // ふたの取っ手。
  ..moveTo(9, 6.3)
  ..lineTo(9, 4.9)
  ..arcToPoint(const Offset(10.6, 3.3), radius: const Radius.circular(1.6))
  ..lineTo(13.4, 3.3)
  ..arcToPoint(const Offset(15, 4.9), radius: const Radius.circular(1.6))
  ..lineTo(15, 6.3)
  // 本体。
  ..moveTo(5.8, 6.3)
  ..lineTo(6.7, 18.6)
  ..arcToPoint(
    const Offset(8.9, 20.7),
    radius: const Radius.circular(2.2),
    clockwise: false,
  )
  ..lineTo(15.1, 20.7)
  ..arcToPoint(
    const Offset(17.3, 18.6),
    radius: const Radius.circular(2.2),
    clockwise: false,
  )
  ..lineTo(18.2, 6.3)
  ..moveTo(10, 10.2)
  ..lineTo(10.3, 16.8)
  ..moveTo(14, 10.2)
  ..lineTo(13.7, 16.8);

Path _search() => Path()
  ..addOval(Rect.fromCircle(center: const Offset(10.6, 10.6), radius: 6.8))
  ..moveTo(15.7, 15.7)
  ..lineTo(20.5, 20.5);

Path _hideKeyboard() {
  final path = Path()..addRRect(_box(2.5, 3.5, 19, 11.5, 2.4));
  // 丸い線端だけで、キーの点を打つ。
  for (var x = 6.0; x <= 18; x += 3) {
    path
      ..moveTo(x, 7.2)
      ..lineTo(x + 0.01, 7.2);
  }
  return path
    ..moveTo(8, 11.3)
    ..lineTo(16, 11.3)
    ..moveTo(9, 18.4)
    ..lineTo(12, 20.8)
    ..lineTo(15, 18.4);
}

Path _gear() {
  const teeth = 8;
  const step = 2 * math.pi / teeth;
  return Path()
    ..addPolygon([
      for (var i = 0; i < teeth; i++)
        for (final (offset, radius) in const [
          (-0.3, 7.3),
          (-0.18, 9.6),
          (0.18, 9.6),
          (0.3, 7.3),
        ])
          const Offset(12, 12) +
              Offset.fromDirection((i + offset) * step - math.pi / 2, radius),
    ], true)
    ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3));
}

Path _plus() => Path()
  ..moveTo(12, 4)
  ..lineTo(12, 20)
  ..moveTo(4, 12)
  ..lineTo(20, 12);
