import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sugu_memo/memo_card.dart';
import 'package:sugu_memo/memo_panel.dart';
import 'package:sugu_memo/swipe_delete.dart';

import 'helpers.dart';

void main() {
  const mobile = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  Rect panel(WidgetTester tester) => tester.getRect(find.byType(MemoPanel));

  ScrollController scrollOf(WidgetTester tester) =>
      tester.widget<TextField>(currentField(tester)).scrollController!;

  /// 本文の [offset] 文字目にあるカーソルの、画面の中での位置。
  Rect caretAt(WidgetTester tester, int offset) {
    final editable = tester
        .state<EditableTextState>(
          find.descendant(
            of: currentField(tester),
            matching: find.byType(EditableText),
          ),
        )
        .renderEditable;
    return editable
        .getLocalRectForCaret(TextPosition(offset: offset))
        .shift(editable.localToGlobal(Offset.zero));
  }

  final long = [for (var i = 0; i < 80; i++) '$i 行目'].join('\n');

  testWidgets('末尾まで送ると、最後の行がパネルの上に出る', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: [long]);
    final scroll = scrollOf(tester);
    scroll.jumpTo(0);
    await tester.pump();
    expect(caretAt(tester, long.length).top, greaterThan(panel(tester).bottom));
    for (var i = 0; i < 6; i++) {
      await tester.drag(currentField(tester), const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(scroll.offset, scroll.position.maxScrollExtent);
    expect(
      caretAt(tester, long.length).bottom,
      lessThanOrEqualTo(panel(tester).top),
    );
  }, variant: mobile);

  testWidgets('送る途中の文字は、パネルの後ろにも描く', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: [long]);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: currentField(tester),
              matching: find.byType(EditableText),
            ),
          )
          .clipBehavior,
      Clip.none,
    );
    // ただし、パネルの下の隙間には出さない。
    final clip = find.descendant(
      of: find.ancestor(
        of: currentField(tester),
        matching: find.byType(MemoCard),
      ),
      matching: find.byWidgetPredicate(
        (widget) => widget is ClipRect && widget.clipper != null,
      ),
    );
    final visible = tester
        .widget<ClipRect>(clip)
        .clipper!
        .getClip(tester.getSize(clip))
        .shift(tester.getTopLeft(clip));
    expect(visible.bottom, closeTo(panel(tester).bottom, 0.01));
  });

  testWidgets('キーボードを開いて書き足しても、カーソルがパネルに隠れない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: [long]);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    expect(panel(tester).bottom, lessThanOrEqualTo(844 - 336));
    for (final text in [long, '$long\n続き', '$long\n続き\n']) {
      tester.testTextInput.enterText(text);
      await tester.pumpAndSettle();
      final caret = caretAt(tester, text.length);
      expect(caret.bottom, lessThanOrEqualTo(panel(tester).top));
      expect(caret.top, greaterThan(0));
    }
  }, variant: mobile);

  group('キーボードを閉じるボタン', () {
    final button = find.widgetWithIcon(
      IconButton,
      Icons.keyboard_hide_outlined,
    );

    testWidgets('キーボードを開いている間だけ出て、ほかの配置を動かさない', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['A', 'B']);
      expect(button, findsNothing);

      /// パネルの左上を基準にした、各部品の位置。
      List<Rect> layout() => [
        for (final finder in [
          find.byType(MemoPanel),
          for (final tooltip in ['コピー', 'ページを削除', '検索', '新しいページ'])
            find.byTooltip(tooltip),
          find.text('1文字'),
        ])
          tester.getRect(finder).shift(-panel(tester).topLeft),
      ];
      final closed = layout();

      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);
      expect(layout(), closed);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      expect(layout(), closed);
    }, variant: mobile);

    for (final width in [320.0, 390.0]) {
      testWidgets('幅 $width で、48px の範囲に触れると閉じる', (tester) async {
        usePhoneScreen(tester);
        tester.view.physicalSize = Size(width, 844);
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await launch(tester, pages: ['A', 'B']);
        expect(isEditing(tester), isTrue);
        expect(tester.testTextInput.isVisible, isTrue);

        final rect = tester.getRect(button);
        expect(rect.size, const Size.square(48));
        expect(panel(tester).expandToInclude(rect), panel(tester));
        expect(
          rect.overlaps(tester.getRect(find.byTooltip('新しいページ'))),
          isFalse,
        );

        // 端のほうに触れても、後ろのページ送りにはならない。
        await tester.tapAt(rect.topLeft + const Offset(3, 3));
        await tester.pumpAndSettle();
        expect(isEditing(tester), isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(currentText(tester), 'A');
      }, variant: mobile);
    }

    testWidgets('ボタンの上からでも、横になぞればめくれる', (tester) async {
      usePhoneScreen(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await launch(tester, pages: ['A', 'B']);
      await tester.timedDragFrom(
        tester.getCenter(button),
        const Offset(-240, 0),
        const Duration(milliseconds: 250),
      );
      await tester.pumpAndSettle();
      expect(currentText(tester), 'B');
      expect(isEditing(tester), isTrue);
    }, variant: mobile);
  });

  testWidgets('パネルに触れても、後ろの本文には届かない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: [long]);
    final scroll = scrollOf(tester)..jumpTo(0);
    await tester.pump();
    final selection = controllerOf(tester).selection;
    // 文字数の表示のあたり。
    final spot = panel(tester).bottomCenter - const Offset(0, 24);
    await tester.tapAt(spot);
    await tester.pumpAndSettle();
    await tester.dragFrom(spot, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(controllerOf(tester).selection, selection);
    expect(scroll.offset, 0);
  }, variant: mobile);

  testWidgets('パネルのすぐ上から、本文を送れる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: [long]);
    final scroll = scrollOf(tester)..jumpTo(0);
    await tester.pump();
    await tester.dragFrom(
      panel(tester).topCenter - const Offset(0, 8),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(100));
    expect(find.byType(AlertDialog), findsNothing);
  }, variant: mobile);

  testWidgets('めくる間は動かず、紙を持ち上げると一緒に上がる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B']);
    final rest = panel(tester);
    final turning = await tester.startGesture(const Offset(300, 300));
    for (var i = 0; i < 5; i++) {
      await turning.moveBy(const Offset(-20, 0));
      await tester.pump();
    }
    expect(panel(tester), rest);
    await turning.up();
    await tester.pumpAndSettle();

    final paper = tester.getRect(currentField(tester));
    final lifting = await tester.startGesture(
      tester.getCenter(find.byType(SwipeDeleteStrip)),
    );
    for (var i = 0; i < 5; i++) {
      await lifting.moveBy(const Offset(0, -10));
      await tester.pump();
    }
    final lift = paper.top - tester.getRect(currentField(tester)).top;
    expect(lift, greaterThan(10));
    expect(panel(tester).top, closeTo(rest.top - lift, 0.01));
    await lifting.cancel();
    await tester.pumpAndSettle();
    expect(panel(tester), rest);
  });
}
