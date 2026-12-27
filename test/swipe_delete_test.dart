import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sugu_memo/memo_page.dart';
import 'package:sugu_memo/memo_panel.dart';
import 'package:sugu_memo/page_indicator.dart';
import 'package:sugu_memo/swipe_delete.dart';

import 'helpers.dart';

const question = 'このページを削除しますか？';

void main() {
  Rect strip(WidgetTester tester) =>
      tester.getRect(find.byType(SwipeDeleteStrip));

  /// 帯の上に指を置き、[distance] だけゆっくり上へなぞる。
  Future<TestGesture> pull(
    WidgetTester tester,
    double distance, {
    Offset? from,
  }) async {
    final gesture = await tester.startGesture(from ?? strip(tester).center);
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, -distance / 10));
      await tester.pump(const Duration(milliseconds: 30));
    }
    // 指を止めてから離し、払い上げと区別する。
    await tester.pump(const Duration(milliseconds: 300));
    return gesture;
  }

  Future<void> swipeUp(WidgetTester tester, {double distance = 90}) async {
    final gesture = await pull(tester, distance);
    await gesture.up();
    await tester.pumpAndSettle();
  }

  test('距離か速さが足りれば削除に進み、下へ払えばやめる', () {
    bool check(double distance, double velocity) =>
        shouldDeleteOnRelease(distance: distance, velocity: velocity);
    expect(check(59, 0), isFalse);
    expect(check(60, 0), isTrue);
    expect(check(30, 699), isFalse);
    expect(check(30, 700), isTrue);
    expect(check(10, 3000), isFalse);
    expect(check(-80, 0), isFalse);
    expect(check(120, -700), isFalse);
  });

  test('紙はなめらかに持ち上がり、上がりすぎない', () {
    expect(liftFor(0), 0);
    expect(liftFor(18), 0);
    expect(liftFor(60), inInclusiveRange(30, 45));
    expect(liftFor(2000), lessThanOrEqualTo(64));
  });

  test('抜粋は文字のある最初の行', () {
    expect(firstLineOf('\n \n　買い物 \r\n牛乳'), '買い物');
    expect(firstLineOf('一行だけ'), '一行だけ');
  });

  testWidgets('帯は画面の下端に重なり、ピルとそのまわりを含む', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A']);
    final paper = tester.getRect(currentField(tester));
    final pill = tester.getRect(find.byType(MemoPanel));
    expect(strip(tester), pillMarginFor(390).inflateRect(pill));
    expect(strip(tester).height, greaterThanOrEqualTo(48));
    expect(strip(tester).width, paper.width);
    expect(strip(tester).bottom, paper.bottom);
    expect(paper.expandToInclude(strip(tester)), paper);
    expect(strip(tester).top, greaterThanOrEqualTo(textArea(tester).bottom));
  });

  testWidgets('なぞると紙が持ち上がり、足りなければ元に戻る', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B']);
    final top = tester.getTopLeft(currentField(tester)).dy;

    final gesture = await pull(tester, 50);
    expect(tester.getTopLeft(currentField(tester)).dy, lessThan(top - 10));
    expect(find.text('上へスワイプで削除'), findsOneWidget);
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    expect(find.text('離して削除'), findsOneWidget);
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text(question), findsNothing);
    expect(find.text('上へスワイプで削除'), findsNothing);
    expect(tester.getTopLeft(currentField(tester)).dy, top);
    expect(currentText(tester), 'A');
    expect(savedPages(prefs), ['A', 'B']);
  });

  testWidgets('短くても、素早く払い上げれば確認が出る', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A']);
    // 実機と同じくらいの間隔で動きを届ける。
    await tester.timedDragFrom(
      strip(tester).center,
      const Offset(0, -45),
      const Duration(milliseconds: 40),
      frequency: 120,
    );
    await tester.pumpAndSettle();
    expect(find.text(question), findsOneWidget);
  });

  testWidgets('帯の上端や左右の端からでもなぞれる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A']);
    final rect = strip(tester);
    for (final from in [
      rect.topCenter + const Offset(0, 2),
      rect.centerLeft + const Offset(2, 0),
      rect.centerRight - const Offset(2, 0),
      // ボタンの上からでもよい。
      tester.getCenter(find.byTooltip('コピー')),
      tester.getCenter(find.byTooltip('新しいページ')),
    ]) {
      final gesture = await pull(tester, 90, from: from);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text(question), findsOneWidget);
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('紙の上をなぞっても、本文が動くだけで削除にはならない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['行\n' * 80]);
    final controller = tester
        .widget<TextField>(currentField(tester))
        .scrollController!;
    controller.jumpTo(0);
    await tester.pump();
    final gesture = await pull(
      tester,
      200,
      from: strip(tester).topCenter - const Offset(0, 60),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(100));
    expect(find.text(question), findsNothing);
  });

  testWidgets('キャンセルすると何も変わらず、続きを書ける', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B']);
    final top = tester.getTopLeft(currentField(tester)).dy;
    for (final dismiss in [
      () => tester.tap(find.text('キャンセル')),
      () => tester.tapAt(const Offset(10, 10)),
    ]) {
      await swipeUp(tester);
      expect(find.text(question), findsOneWidget);
      await dismiss();
      await tester.pumpAndSettle();
      expect(find.text(question), findsNothing);
      expect(find.text('元に戻す'), findsNothing);
      expect(tester.getTopLeft(currentField(tester)).dy, top);
      expect(currentText(tester), 'A');
      expect(isEditing(tester), isTrue);
    }
    expect(savedPages(prefs), ['A', 'B']);
  });

  testWidgets('確認には最初の行だけを 1 行で出す', (tester) async {
    usePhoneScreen(tester);
    final line = '長い一行目' * 20;
    await launch(tester, pages: ['\n$line\n二行目']);
    await swipeUp(tester);
    final snippet = tester.widget<Text>(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(line)),
    );
    expect(snippet.maxLines, 1);
    expect(snippet.overflow, TextOverflow.ellipsis);
  });

  testWidgets('削除すると隣のページが開き、元に戻せる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B', 'C'], current: 1);
    final top = tester.getTopLeft(currentField(tester)).dy;
    await swipeUp(tester);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'C');
    expect(tester.getTopLeft(currentField(tester)).dy, top);
    expect(savedPages(prefs), ['A', 'C']);
    expect(isEditing(tester), isTrue);

    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
    expect(savedPages(prefs), ['A', 'B', 'C']);
    expect(savedCurrent(prefs), 1);
  });

  testWidgets('キーボードを閉じていたら、削除しても閉じたままにする', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B']);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    await swipeUp(tester);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
    expect(isEditing(tester), isFalse);
  });

  testWidgets('最後の 1 枚を削除しても、空のページが残る', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A']);
    await swipeUp(tester);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), '');
    expect(savedPages(prefs), isEmpty);
    expect(find.text('元に戻す'), findsOneWidget);
    await tester.pump(undoDuration);
    await tester.pumpAndSettle();
    expect(find.text('元に戻す'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('空にしたページも、確認してから削除し、元に戻せる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B', 'C'], current: 1);
    await tester.enterText(currentField(tester), '');
    await swipeUp(tester);
    expect(find.text(question), findsOneWidget);
    expect(find.text('空白のページ'), findsOneWidget);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'A');
    expect(savedPages(prefs), ['A', 'C']);
    expect(tester.widget<PageIndicator>(find.byType(PageIndicator)).length, 3);

    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(currentText(tester), '');
    final indicator = tester.widget<PageIndicator>(find.byType(PageIndicator));
    expect(indicator.current, 1);
    expect(indicator.length, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('続けて空のページを削除しても、まとめて元の位置に戻せる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B', 'C', 'D'], current: 1);
    await swipeUp(tester);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'C');
    await tester.enterText(currentField(tester), '');
    await swipeUp(tester);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'A');
    expect(find.text('2ページを削除しました'), findsOneWidget);
    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
    expect(savedPages(prefs), ['A', 'B', 'D']);
  });

  testWidgets('末尾の空ページを削除すると 1 つ前が開き、元に戻せる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B'], current: 2);
    PageIndicator indicator() =>
        tester.widget<PageIndicator>(find.byType(PageIndicator));
    await swipeUp(tester);
    expect(find.text(question), findsOneWidget);
    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
    expect(indicator().current, 1);
    expect(indicator().length, 3);
    expect(savedPages(prefs), ['A', 'B']);

    await tester.tap(find.text('元に戻す'));
    await tester.pumpAndSettle();
    expect(currentText(tester), '');
    expect(indicator().current, 2);
    expect(indicator().length, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('空のページ 1 枚だけのときは何も起きない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester);
    final top = tester.getTopLeft(currentField(tester)).dy;
    final gesture = await pull(tester, 90);
    expect(tester.getTopLeft(currentField(tester)).dy, top);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text(question), findsNothing);
    expect(tester.widget<PageIndicator>(find.byType(PageIndicator)).length, 1);
  });

  testWidgets('ページ位置の左右のタップで、前後にめくれる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B']);
    final position = tester.getRect(find.byType(PageIndicator));
    await tester.tapAt(position.centerRight - const Offset(8, 0));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
    await tester.tapAt(position.centerLeft + const Offset(8, 0));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'A');
  });

  for (final size in [const Size(320, 568), const Size(844, 390)]) {
    testWidgets('文字 3 倍・$size でも確認が崩れない', (tester) async {
      usePhoneScreen(tester);
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await launch(tester, pages: ['メモ' * 60, 'B']);
      await swipeUp(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('削除'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('削除'));
      await tester.pumpAndSettle();
      expect(currentText(tester), 'B');
      expect(tester.takeException(), isNull);
    });
  }
}
