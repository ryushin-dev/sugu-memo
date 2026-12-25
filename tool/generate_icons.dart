// アプリアイコンの原画と、各サイズの書き出し。
//
//   flutter test tool/generate_icons.dart
//
// 絵柄は [_paintMark] にベクターで描いてあり、iOS・Android・Web のすべての
// アイコンをここから作る。追加のツールは要らない(描画のために flutter test で動かす)。
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

const _amberTop = Color(0xFFEDB04E);
const _amberBottom = Color(0xFFD98F22);
const _paper = Color(0xFFFFFDF8);
const _fold = Color(0xFFF3D9A6);
const _line = Color(0xFFE2A548);

enum _Shape {
  /// 全面を塗る。OS 側で角を丸める iOS と、maskable 用。
  full,

  /// 角を丸めた四角。まわりは透明。
  rounded,

  /// 絵柄だけ。Android のアダプティブアイコンの前景用。
  glyph,
}

/// 1 辺 100 の座標で絵柄を描く。角をめくった 1 枚の紙。
void _paintMark(Canvas canvas, _Shape shape, double glyphScale) {
  const bounds = Rect.fromLTWH(0, 0, 100, 100);
  if (shape != _Shape.glyph) {
    final background = Paint()
      ..shader = Gradient.linear(bounds.topCenter, bounds.bottomCenter, const [
        _amberTop,
        _amberBottom,
      ]);
    shape == _Shape.full
        ? canvas.drawRect(bounds, background)
        : canvas.drawRRect(
            RRect.fromRectAndRadius(bounds, const Radius.circular(23)),
            background,
          );
  }

  canvas
    ..translate(50, 50)
    ..scale(glyphScale)
    ..translate(-50, -50);

  const left = 27.0, top = 21.0, right = 73.0, bottom = 79.0;
  const radius = Radius.circular(7);
  const corner = 17.0;
  canvas.drawPath(
    Path()
      ..moveTo(left + 7, top)
      ..lineTo(right - 7, top)
      ..arcToPoint(const Offset(right, top + 7), radius: radius)
      ..lineTo(right, bottom - corner)
      ..lineTo(right - corner, bottom)
      ..lineTo(left + 7, bottom)
      ..arcToPoint(const Offset(left, bottom - 7), radius: radius)
      ..lineTo(left, top + 7)
      ..arcToPoint(const Offset(left + 7, top), radius: radius)
      ..close(),
    Paint()..color = _paper,
  );
  // めくれた角。
  canvas.drawPath(
    Path()
      ..moveTo(right, bottom - corner)
      ..lineTo(right - corner + 5, bottom - corner)
      ..arcToPoint(
        const Offset(right - corner, bottom - corner + 5),
        radius: const Radius.circular(5),
        clockwise: false,
      )
      ..lineTo(right - corner, bottom)
      ..close(),
    Paint()..color = _fold,
  );
  final line = Paint()
    ..color = _line
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
  canvas
    ..drawLine(const Offset(38.5, 38), const Offset(61.5, 38), line)
    ..drawLine(const Offset(38.5, 50), const Offset(53, 50), line);
}

Future<void> _write(
  String path,
  int size, {
  _Shape shape = _Shape.full,
  double glyphScale = 1,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)..scale(size / 100);
  _paintMark(canvas, shape, glyphScale);
  final image = await recorder.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ImageByteFormat.rawStraightRgba);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(
      _encodePng(data!.buffer.asUint8List(), size, shape != _Shape.full),
    );
}

/// App Store は透明度を持つ画像を受け付けないため、[alpha] が false なら RGB で書く。
Uint8List _encodePng(Uint8List rgba, int size, bool alpha) {
  final rows = BytesBuilder();
  for (var y = 0; y < size; y++) {
    rows.addByte(0);
    for (var x = 0; x < size; x++) {
      final i = (y * size + x) * 4;
      rows.add(Uint8List.sublistView(rgba, i, i + (alpha ? 4 : 3)));
    }
  }
  final header = ByteData(13)
    ..setUint32(0, size)
    ..setUint32(4, size)
    ..setUint8(8, 8)
    ..setUint8(9, alpha ? 6 : 2);
  final png = BytesBuilder()
    ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    png
      ..add(_uint32(data.length))
      ..add(body)
      ..add(_uint32(_crc32(body)));
  }

  chunk('IHDR', header.buffer.asUint8List());
  chunk('IDAT', ZLibCodec(level: 9).encode(rows.takeBytes()));
  chunk('IEND', const []);
  return png.takeBytes();
}

Uint8List _uint32(int value) =>
    (ByteData(4)..setUint32(0, value)).buffer.asUint8List();

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

void main() {
  test('アイコンを書き出す', () async {
    const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App';
    const iosSizes = <(String, List<int>)>[
      ('20', [1, 2, 3]),
      ('29', [1, 2, 3]),
      ('40', [1, 2, 3]),
      ('60', [2, 3]),
      ('76', [1, 2]),
      ('83.5', [2]),
      ('1024', [1]),
    ];
    for (final (points, scales) in iosSizes) {
      for (final scale in scales) {
        await _write(
          '$ios-${points}x$points@${scale}x.png',
          (double.parse(points) * scale).round(),
        );
      }
    }

    const res = 'android/app/src/main/res';
    const densities = {
      'mdpi': 1.0,
      'hdpi': 1.5,
      'xhdpi': 2.0,
      'xxhdpi': 3.0,
      'xxxhdpi': 4.0,
    };
    for (final MapEntry(key: name, value: density) in densities.entries) {
      await _write(
        '$res/mipmap-$name/ic_launcher.png',
        (48 * density).round(),
        shape: _Shape.rounded,
      );
      // 108dp のうち見えるのは中央の 72dp なので、その分だけ小さく描く。
      await _write(
        '$res/mipmap-$name/ic_launcher_foreground.png',
        (108 * density).round(),
        shape: _Shape.glyph,
        glyphScale: 0.62,
      );
    }

    await _write('web/favicon.png', 48, shape: _Shape.rounded, glyphScale: 1.1);
    await _write('web/icons/apple-touch-icon.png', 180);
    for (final size in [192, 512]) {
      await _write('web/icons/Icon-$size.png', size, shape: _Shape.rounded);
      await _write('web/icons/Icon-maskable-$size.png', size, glyphScale: 0.88);
    }
  });
}
