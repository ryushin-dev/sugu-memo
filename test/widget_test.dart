import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sugu_memo/ad_banner.dart';
import 'package:sugu_memo/ad_banner_web.dart' as web;
import 'package:sugu_memo/memo_book.dart';
import 'package:sugu_memo/memo_page.dart';

import 'helpers.dart';

void main() {
  testWidgets('起動時に入力欄へフォーカスしキーボードを開く', (tester) async {
    await launch(tester);
    expect(find.text('ここにメモ'), findsOneWidget);
    expect(isEditing(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('最後に開いていたページを、カーソルを末尾にして開く', (tester) async {
    await launch(tester, pages: ['A', '牛乳を買う\n電話する', 'C'], current: 1);
    expect(currentText(tester), '牛乳を買う\n電話する');
    expect(
      controllerOf(tester).selection,
      const TextSelection.collapsed(offset: 10),
    );
  });

  testWidgets('v1 のメモを 1 ページ目として開き、すぐ新しい形式で保存する', (tester) async {
    final prefs = await launch(tester, values: {legacyMemoKey: '古いメモ'});
    expect(currentText(tester), '古いメモ');
    expect(savedPages(prefs), ['古いメモ']);
    expect(prefs.containsKey(legacyMemoKey), isFalse);
  });

  testWidgets('入力が止まってから自動保存し、一瞬だけ印を出す', (tester) async {
    final prefs = await launch(tester);
    double checkOpacity() => tester
        .widget<AnimatedOpacity>(
          find.ancestor(
            of: find.byIcon(Icons.check_rounded),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;

    await tester.enterText(currentField(tester), 'こんにちは👨‍👩‍👧\n。');
    await tester.pump();
    expect(prefs.getString(bookKey), isNull);
    expect(checkOpacity(), 0);
    expect(find.text('7文字'), findsOneWidget);

    await tester.pump(saveDelay);
    await tester.pump();
    expect(savedPages(prefs), ['こんにちは👨‍👩‍👧\n。']);
    expect(checkOpacity(), 1);
    await tester.pump(const Duration(seconds: 2));
    expect(checkOpacity(), 0);
  });

  testWidgets('アプリを離れるときは待たずに保存する', (tester) async {
    final prefs = await launch(tester);
    await tester.enterText(currentField(tester), '途中');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(savedPages(prefs), ['途中']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('削除して元に戻せる', (tester) async {
    final prefs = await launch(tester, pages: ['A', 'B', 'C'], current: 1);
    await tester.tap(find.byTooltip('ページを削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'C');
    expect(savedPages(prefs), ['A', 'C']);
    expect(isEditing(tester), isTrue);

    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
    expect(savedPages(prefs), ['A', 'B', 'C']);
    expect(savedCurrent(prefs), 1);
  });

  testWidgets('続けて削除しても、まとめて元に戻せる', (tester) async {
    final prefs = await launch(tester, pages: ['A', 'B', 'C']);
    await tester.tap(find.byTooltip('ページを削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ページを削除'));
    await tester.pumpAndSettle();
    expect(find.text('2ページを削除しました'), findsOneWidget);
    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(savedPages(prefs), ['A', 'B', 'C']);

    // 復元の直後に削除しても、前の表示の後始末に巻き込まれない。
    await tester.tap(find.byTooltip('ページを削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(savedPages(prefs), ['A', 'B', 'C']);
  });

  testWidgets('「元に戻す」は数秒で消える', (tester) async {
    await launch(tester, pages: ['A']);
    await tester.tap(find.byTooltip('ページを削除'));
    await tester.pumpAndSettle();
    expect(find.text('元に戻す'), findsOneWidget);
    await tester.pump(undoDuration);
    await tester.pumpAndSettle();
    expect(find.text('元に戻す'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('全文をコピーして短く知らせる', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await launch(tester, pages: ['一行目\n二行目']);
    await tester.tap(find.byTooltip('コピー'));
    await tester.pump();
    expect(copied, '一行目\n二行目');
    expect(find.text('コピーしました'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('コピーしました'), findsNothing);
  });

  testWidgets('共有できない環境ではコピーで代える', (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    const share = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(
      share,
      (_) async => throw PlatformException(code: 'unavailable'),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(share, null));

    await launch(tester, pages: ['A']);
    await tester.tap(find.byTooltip('共有'));
    await tester.pump();
    await tester.pump();
    expect(copied, 'A');
    expect(find.text('共有の代わりにコピー'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('空のページではコピー・共有・削除を押せない', (tester) async {
    await launch(tester);
    for (final tooltip in ['コピー', '共有', 'ページを削除']) {
      final button = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip(tooltip),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNull, reason: tooltip);
    }
  });

  group('どの画面でも崩れず、操作部分が重ならない', () {
    const screens = {
      '小さい縦画面': (Size(320, 568), 0.0),
      '縦画面でキーボード表示': (Size(390, 844), 336.0),
      '小さい縦画面でキーボード表示': (Size(320, 568), 260.0),
      '横画面': (Size(844, 390), 0.0),
      '横画面でキーボード表示': (Size(844, 390), 200.0),
      'タブレット': (Size(1194, 834), 0.0),
    };
    for (final MapEntry(key: name, value: (size, keyboard))
        in screens.entries) {
      for (final scale in [1.0, 3.0]) {
        testWidgets('$name・文字 $scale 倍', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);

          await launch(tester, pages: ['メモ' * 60, 'B']);
          final toolbar = tester.getRect(find.byTooltip('新しいページ'));
          final field = tester.getRect(currentField(tester));
          expect(toolbar.bottom, lessThanOrEqualTo(size.height - keyboard));
          expect(field.bottom, lessThanOrEqualTo(toolbar.top));
          expect(field.height, greaterThan(40));

          await tester.tap(find.byTooltip('ページを削除'));
          await tester.pumpAndSettle();
          final undo = tester.getRect(find.byType(SnackBarAction));
          expect(undo.bottom, lessThanOrEqualTo(toolbar.top));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('ダークモードに追随する', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await launch(tester);
    final theme = Theme.of(tester.element(currentField(tester)));
    expect(theme.brightness, Brightness.dark);
  });

  testWidgets('広告がないときは高さを確保しない', (tester) async {
    await launch(tester);
    expect(tester.getSize(find.byType(AdBanner)).height, 0);
  });

  testWidgets('Web プレビューでは広告の代替を 50px で表示する', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Column(children: [web.AdBanner()])),
      ),
    );
    expect(tester.getSize(find.byType(web.AdBanner)).height, 50);
    expect(find.text('広告エリア（Webプレビューでは表示されません）'), findsOneWidget);
  });
}
