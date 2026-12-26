import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sugu_memo/memo_book.dart';
import 'package:sugu_memo/memo_page.dart';
import 'package:sugu_memo/position_bar.dart';

import 'helpers.dart';

void main() {
  const mobile = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  PositionBar bar(WidgetTester tester) =>
      tester.widget<PositionBar>(find.byType(PositionBar));
  double opacity(WidgetTester tester) => bar(tester).opacity.value;

  Future<void> pumpFor(WidgetTester tester, int milliseconds) async {
    for (var i = 0; i < milliseconds; i += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> swipeFrom(WidgetTester tester, Offset start, double dx) async {
    await tester.timedDragFrom(
      start,
      Offset(dx, 0),
      const Duration(milliseconds: 250),
    );
    await tester.pumpAndSettle();
  }

  group('スワイプで新しいページを作る', () {
    for (final (name, start) in [
      ('文字の上', const Offset(300, 60)),
      ('余白', const Offset(300, 360)),
      ('操作パネル', const Offset(300, 420)),
      ('紙の外側の端', const Offset(388, 300)),
    ]) {
      testWidgets('$nameから、キーボードを開いたまま続けて作れる', (tester) async {
        usePhoneScreen(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        final prefs = await launch(tester, pages: ['文字' * 80]);
        for (final text in ['B', 'C']) {
          await swipeFrom(tester, start, -240);
          expect(currentText(tester), '');
          expect(isEditing(tester), isTrue);
          expect(tester.testTextInput.isVisible, isTrue);
          expect(
            tester
                .getCenter(
                  find.descendant(
                    of: currentField(tester),
                    matching: find.text('ここにメモ'),
                  ),
                )
                .dx,
            inInclusiveRange(0, 390),
          );
          expect(find.text('新しいページ'), findsOneWidget);
          // 欄を触らずに、そのまま打てる。
          tester.testTextInput.enterText(text);
          await tester.pump(saveDelay);
          expect(currentText(tester), text);
        }
        expect(savedPages(prefs), ['文字' * 80, 'B', 'C']);
      }, variant: mobile);
    }

    testWidgets('長いメモをスクロールした後でも作れる', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['行\n' * 80]);
      await tester.drag(currentField(tester), const Offset(0, -400));
      await tester.pumpAndSettle();
      await swipeFrom(tester, const Offset(300, 300), -240);
      expect(currentText(tester), '');
      expect(isEditing(tester), isTrue);
    }, variant: mobile);

    testWidgets('ゆっくりなぞって指を止めても、2 割動かせばめくれる', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['A', 'B']);
      Future<void> slowly(double dx) async {
        final gesture = await tester.startGesture(const Offset(200, 400));
        for (var i = 0; i < 20; i++) {
          await gesture.moveBy(Offset(dx / 20, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.up(timeStamp: const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }

      await slowly(-50);
      expect(currentText(tester), 'A');
      await slowly(-130);
      expect(currentText(tester), 'B');
      await slowly(-240);
      expect(currentText(tester), '');
      await slowly(130);
      expect(currentText(tester), 'B');
      await slowly(240);
      expect(currentText(tester), 'A');
      await slowly(130);
      expect(currentText(tester), 'A');
    }, variant: mobile);

    testWidgets('最初のページの手前には作らない', (tester) async {
      usePhoneScreen(tester);
      final prefs = await launch(tester, pages: ['A', 'B']);
      for (var i = 0; i < 3; i++) {
        await swipe(tester, forward: false);
      }
      expect(currentText(tester), 'A');
      expect(savedPages(prefs), ['A', 'B']);
      await swipe(tester, forward: true);
      expect(currentText(tester), 'B');
    }, variant: mobile);

    testWidgets('空のページでスワイプを重ねても増えない', (tester) async {
      usePhoneScreen(tester);
      final prefs = await launch(tester, pages: ['A']);
      for (var i = 0; i < 3; i++) {
        await swipe(tester, forward: true);
      }
      expect(currentText(tester), '');
      expect(savedPages(prefs), ['A']);
      await swipe(tester, forward: false);
      expect(currentText(tester), 'A');
    }, variant: mobile);
  });

  group('現在位置の帯', () {
    testWidgets('めくる間は出たままで、止まると消える', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['A', 'B', 'C', 'D']);
      expect(opacity(tester), 0);

      final gesture = await tester.startGesture(const Offset(320, 400));
      for (var i = 0; i < 13; i++) {
        await gesture.moveBy(const Offset(-20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // 途中で指を止めていても消えない。
      await pumpFor(tester, 3000);
      expect(opacity(tester), 1);
      expect(bar(tester).position, inExclusiveRange(1 / 4, 2 / 4));

      await gesture.up();
      await pumpFor(tester, 600);
      expect(currentText(tester), 'B');
      expect(opacity(tester), 1);
      expect(bar(tester).position, closeTo(2 / 4, 0.001));
      await pumpFor(tester, 2500);
      expect(opacity(tester), 0);
    }, variant: mobile);

    testWidgets('長いメモは、ページの中の位置も表す', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['行\n' * 80, 'B']);
      final scroll = tester
          .widget<TextField>(currentField(tester))
          .scrollController!;
      scroll.jumpTo(0);
      await pumpFor(tester, 100);
      // 自動で送られただけでは出さない。
      expect(opacity(tester), 0);
      final top = bar(tester).position;
      expect(top, inExclusiveRange(0, 0.3));

      await tester.drag(currentField(tester), const Offset(0, -300));
      await pumpFor(tester, 300);
      expect(opacity(tester), 1);
      expect(bar(tester).position, greaterThan(top));
      scroll.jumpTo(scroll.position.maxScrollExtent);
      expect(bar(tester).position, closeTo(1 / 2, 0.001));
      await pumpFor(tester, 4000);
      expect(opacity(tester), 0);
    }, variant: mobile);

    testWidgets('マウスのホイールでも出る', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['行\n' * 80]);
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(180, 300),
          scrollDelta: Offset(0, -100),
        ),
      );
      await pumpFor(tester, 300);
      expect(opacity(tester), 1);
      await pumpFor(tester, 2500);
      expect(opacity(tester), 0);
    });

    testWidgets('入力中や、動かしても位置が変わらないときは出さない', (tester) async {
      usePhoneScreen(tester);
      await launch(tester);
      await swipe(tester, forward: true);
      expect(opacity(tester), 0);
      await tester.enterText(currentField(tester), '行\n' * 80);
      await pumpFor(tester, 300);
      expect(opacity(tester), 0);
      await tester.enterText(currentField(tester), '短い');
      await tester.pumpAndSettle();
      await tester.drag(currentField(tester), const Offset(0, 100));
      await pumpFor(tester, 100);
      expect(opacity(tester), 0);
    }, variant: mobile);

    testWidgets('スクロールの途中で削除しても、出たまま残らない', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['行\n' * 300, 'B']);
      await tester.fling(currentField(tester), const Offset(0, 300), 3000);
      await pumpFor(tester, 100);
      expect(opacity(tester), greaterThan(0));
      await tester.tap(find.byTooltip('ページを削除'));
      await pumpFor(tester, 2500);
      expect(currentText(tester), 'B');
      expect(opacity(tester), 0);
    }, variant: mobile);
  });

  test('全体の中の位置を計算する', () {
    final pages = [Memo('A'), Memo('B'), Memo()];
    expect(overallPosition(pages, 0), 1 / 2);
    expect(overallPosition(pages, 0.5), 1.5 / 2);
    expect(overallPosition(pages, 1), 1);
    // 新しいページへめくる間も、開いた後も、いちばん先にいる。
    expect(overallPosition(pages, 1.5), 1);
    expect(overallPosition(pages, 2), 1);
    // 端を越えて引っ張っても範囲を出ない。
    expect(overallPosition(pages, -0.2), 1 / 2);
    expect(overallPosition(pages, 2.2), 1);
    expect(overallPosition([Memo()], 0), 1);
    for (final memo in pages) {
      memo.dispose();
    }
  });
}
