import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sugu_memo/memo_card.dart';
import 'package:sugu_memo/memo_page.dart';

import 'helpers.dart';

void main() {
  const mobile = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('最後のページの先へスワイプすると新しいページになる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A']);
    await swipe(tester, forward: true);
    expect(currentText(tester), '');
    expect(isEditing(tester), isTrue);

    await tester.enterText(currentField(tester), 'B');
    await tester.pump(saveDelay);
    expect(savedPages(prefs), ['A', 'B']);
    expect(savedCurrent(prefs), 1);

    await swipe(tester, forward: false);
    expect(currentText(tester), 'A');
    expect(savedCurrent(prefs), 0);
  }, variant: mobile);

  testWidgets('空のまま離れたページは残らない', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A', 'B', 'C'], current: 1);
    await tester.enterText(currentField(tester), '');
    await swipe(tester, forward: true);
    expect(currentText(tester), 'C');
    expect(savedPages(prefs), ['A', 'C']);
    expect(savedCurrent(prefs), 1);

    await swipe(tester, forward: false);
    expect(currentText(tester), 'A');
  }, variant: mobile);

  testWidgets('空のページの先にはめくれない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester);
    await swipe(tester, forward: true);
    expect(currentText(tester), '');
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('離れたページからも＋で新しいページを開ける', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B', 'C', 'D']);
    await tester.tap(find.byTooltip('新しいページ'));
    await tester.pumpAndSettle();
    expect(currentText(tester), '');
    expect(isEditing(tester), isTrue);
  });

  testWidgets('書いている途中でめくると、そのまま次のページに書ける', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B']);
    expect(isEditing(tester), isTrue);
    await swipe(tester, forward: true);
    expect(currentText(tester), 'B');
    expect(isEditing(tester), isTrue);
  });

  testWidgets('キーボードを閉じてめくったときは、閉じたままにする', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B']);
    await tester.drag(currentField(tester), const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(isEditing(tester), isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    await swipe(tester, forward: true);
    expect(currentText(tester), 'B');
    expect(isEditing(tester), isFalse);
  }, variant: mobile);

  testWidgets('長いメモは上へのスクロールではキーボードを閉じない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['行\n' * 80]);
    await tester.drag(currentField(tester), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(isEditing(tester), isTrue);
  }, variant: mobile);

  testWidgets('画面の端に触れてもめくれず、めくる間だけ紙の境目が見える', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B']);
    for (final x in [2.0, 388.0]) {
      await tester.tapAt(Offset(x, 200));
      await tester.pumpAndSettle();
      expect(currentText(tester), 'A');
    }

    List<Rect> papers() => [
      for (final element in find.byType(MemoCard).evaluate())
        tester.getRect(find.byWidget(element.widget)),
    ]..sort((a, b) => a.left.compareTo(b.left));
    // 隣の紙は、画面のすぐ外に用意してある。
    expect(papers().first.left, closeTo(0, 0.01));
    expect(papers().first.right, closeTo(390, 0.01));
    expect(papers()[1].left, closeTo(406, 0.01));

    final gesture = await tester.startGesture(const Offset(300, 300));
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(-30, 0));
      await tester.pump();
    }
    expect(papers().first.right, inExclusiveRange(200, 374));
    expect(papers()[1].left - papers().first.right, closeTo(16, 0.01));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
  });

  testWidgets('ページ位置を数字で示し、開いた新しいページも数える', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B', 'C']);
    expect(find.text('1 / 3'), findsOneWidget);
    for (final position in ['2 / 3', '3 / 3', '4 / 4']) {
      await swipe(tester, forward: true);
      expect(find.text(position), findsOneWidget);
    }
  });

  testWidgets('ページが多くても、位置を数字で示す', (tester) async {
    usePhoneScreen(tester);
    await launch(
      tester,
      pages: [for (var i = 1; i <= 12; i++) '$i'],
      current: 2,
    );
    expect(find.text('3 / 12'), findsOneWidget);
  });

  testWidgets('めくり方の案内は、一度めくるまで出す', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester);
    expect(find.textContaining('スワイプ'), findsOneWidget);
    await tester.enterText(currentField(tester), 'A');
    await tester.pumpAndSettle();
    await swipe(tester, forward: true);
    expect(currentText(tester), '');
    expect(find.textContaining('スワイプ'), findsNothing);
    expect(prefs.getBool(swipeTipDoneKey), isTrue);
  });

  testWidgets('一気に動く素早いスワイプでもめくれる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A' * 200, 'B']);
    final gesture = await tester.startGesture(const Offset(300, 60));
    for (var i = 1; i <= 4; i++) {
      await gesture.moveBy(
        const Offset(-40, 3),
        timeStamp: Duration(milliseconds: 16 * i),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up(timeStamp: const Duration(milliseconds: 80));
    await tester.pumpAndSettle();
    expect(currentText(tester), 'B');
  }, variant: mobile);

  testWidgets('長押しでの文字選択はページ送りに奪われない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['alpha beta gamma delta', 'B']);
    final gesture = await tester.startGesture(const Offset(60, 45));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(currentText(tester), startsWith('alpha'));
    if (defaultTargetPlatform == TargetPlatform.android) {
      expect(controllerOf(tester).selection.isCollapsed, isFalse);
    }
  }, variant: mobile);

  testWidgets('横スクロールはひと続きの動きで 1 ページだけめくる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B', 'C']);
    var time = const Duration(seconds: 1);
    Future<void> scroll(Offset delta) async {
      for (var i = 0; i < 12; i++) {
        time += const Duration(milliseconds: 16);
        await tester.sendEventToBinding(
          PointerScrollEvent(
            timeStamp: time,
            position: const Offset(180, 300),
            scrollDelta: delta,
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      time += const Duration(seconds: 1);
    }

    await scroll(const Offset(15, 2));
    expect(currentText(tester), 'B');
    await scroll(const Offset(15, 2));
    expect(currentText(tester), 'C');
    await scroll(const Offset(-15, 2));
    expect(currentText(tester), 'B');
    await scroll(const Offset(2, 15));
    expect(currentText(tester), 'B');
  });
}
