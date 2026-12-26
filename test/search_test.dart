import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sugu_memo/match_flash.dart';
import 'package:sugu_memo/memo_page.dart';
import 'package:sugu_memo/search_page.dart';

import 'helpers.dart';

void main() {
  final page = find.byType(SearchPage);
  final field = find.descendant(of: page, matching: find.byType(TextField));

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(find.byTooltip('検索'));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String query) async {
    await tester.enterText(field, query);
    await tester.pump();
  }

  MatchFlashPainter flash(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((widget) => widget.painter)
      .whereType<MatchFlashPainter>()
      .firstWhere((painter) => painter.controller == controllerOf(tester));

  testWidgets('打つそばから結果が出て、触れるとそのページへ移る', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(
      tester,
      pages: ['A', 'B', 'C', 'D', '朝はコーヒー', 'F'],
    );
    await openSearch(tester);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(find.text('ことばの一部でも見つかります'), findsOneWidget);

    await type(tester, 'こーひ');
    expect(find.text('5ページ目'), findsOneWidget);
    await tester.tap(find.text('5ページ目'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(page, findsNothing);
    expect(currentText(tester), '朝はコーヒー');
    expect(flash(tester).opacity.value, 1);
    expect(flash(tester).highlight!.ranges, [
      const TextRange(start: 2, end: 5),
    ]);

    await tester.pumpAndSettle();
    expect(flash(tester).opacity.value, 0);
    // まず読めるように、キーボードは開かない。
    expect(isEditing(tester), isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(savedCurrent(prefs), 4);

    // 移った先でも、これまでどおり書けてめくれる。
    await tester.enterText(currentField(tester), '朝は紅茶');
    await tester.pump(saveDelay);
    expect(savedPages(prefs)[4], '朝は紅茶');
    await swipe(tester, forward: true);
    expect(currentText(tester), 'F');
  });

  testWidgets('開いているページの結果でも、一致した箇所まで送る', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['${'行\n' * 100}牛乳\n${'行\n' * 100}']);
    await openSearch(tester);
    await type(tester, '牛乳');
    await tester.tap(find.text('1ページ目'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final painter = flash(tester);
    final (editable, _) = painter.findEditable()!;
    final range = painter.highlight!.ranges.single;
    final box = editable
        .getBoxesForSelection(
          TextSelection(baseOffset: range.start, extentOffset: range.end),
        )
        .first;
    expect(box.top, greaterThanOrEqualTo(0));
    expect(box.bottom, lessThanOrEqualTo(editable.size.height));
    expect(painter.opacity.value, 1);
    await tester.pumpAndSettle();
    expect(isEditing(tester), isFalse);
  });

  test('同じ行で分かれた範囲はつなげ、行をまたぐ範囲は分けておく', () {
    const ltr = TextDirection.ltr;
    expect(
      joinBoxes(const [
        TextBox.fromLTRBD(50, 0, 70, 20, ltr),
        TextBox.fromLTRBD(70, 1, 90, 21, ltr),
        TextBox.fromLTRBD(0, 28, 60, 48, ltr),
      ]),
      const [Rect.fromLTRB(50, 0, 90, 21), Rect.fromLTRB(0, 28, 60, 48)],
    );
  });

  testWidgets('閉じると、元のページの続きをそのまま書ける', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B'], current: 1);
    expect(isEditing(tester), isTrue);
    await openSearch(tester);
    await type(tester, 'A');
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
    expect(isEditing(tester), isTrue);

    // 使わなかった検索語は残さない。
    await openSearch(tester);
    expect(tester.widget<TextField>(field).controller!.text, '');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(page, findsNothing);
  });

  testWidgets('結果から開いた後は、検索語を選んだ状態で開き直す', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['牛乳 1', '牛乳 2']);
    await openSearch(tester);
    await type(tester, '牛乳');
    await tester.tap(find.text('2ページ目'));
    await tester.pumpAndSettle();
    await openSearch(tester);
    expect(find.text('1ページ目'), findsOneWidget);
    final query = tester.widget<TextField>(field).controller!;
    expect(query.selection.textInside(query.text), '牛乳');

    await tester.tap(find.byTooltip('検索語を消す'));
    await tester.pump();
    expect(find.text('ことばの一部でも見つかります'), findsOneWidget);
    await type(tester, '卵');
    expect(find.text('見つかりませんでした'), findsOneWidget);
  });

  testWidgets('保存前の本文も見つかり、空にしたページは移った後に片付く', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B', 'C'], current: 1);
    await tester.enterText(currentField(tester), '');
    await openSearch(tester);
    await type(tester, 'c');
    expect(find.text('2ページ目'), findsOneWidget);
    await tester.tap(find.text('2ページ目'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'C');
    expect(savedPages(prefs), ['A', 'C']);
    expect(savedCurrent(prefs), 1);

    await tester.enterText(currentField(tester), '打った直後');
    await openSearch(tester);
    await type(tester, '直後');
    expect(find.text('2ページ目'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('削除したページは結果に出ず、移った後でも元に戻せる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['メモ A', 'メモ B', 'メモ C']);
    await tester.tap(find.byTooltip('ページを削除'));
    await tester.pump(const Duration(milliseconds: 500));
    await openSearch(tester);
    await type(tester, 'メモ');
    expect(find.text('2ページ目'), findsOneWidget);
    expect(find.text('3ページ目'), findsNothing);
    await tester.tap(find.text('2ページ目'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(currentText(tester), 'メモ C');
    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(savedPages(prefs), ['メモ A', 'メモ B', 'メモ C']);
    expect(currentText(tester), 'メモ A');
  });

  group('どの画面でも崩れない', () {
    const screens = {
      '小さい縦画面でキーボード表示': (Size(320, 568), 260.0),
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
          await openSearch(tester);
          await type(tester, 'ない');
          expect(find.text('見つかりませんでした'), findsOneWidget);
          await type(tester, 'メモ');
          await tester.tap(find.text('1ページ目'));
          await tester.pumpAndSettle();
          expect(page, findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
