import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sugu_memo/app_settings.dart';
import 'package:sugu_memo/line_icon.dart';
import 'package:sugu_memo/memo_card.dart';
import 'package:sugu_memo/memo_page.dart';
import 'package:sugu_memo/memo_panel.dart';
import 'package:sugu_memo/swipe_delete.dart';
import 'package:sugu_memo/theme.dart';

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
    // ただし、上下の端では紙の色へ溶かして、切れ端を見せない。
    final fades = find.descendant(
      of: find.ancestor(
        of: currentField(tester),
        matching: find.byType(MemoCard),
      ),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient != null,
      ),
    );
    expect(fades, findsNWidgets(2));
    final area = textArea(tester);
    expect(
      tester.getRect(fades.first).bottom,
      lessThanOrEqualTo(area.top + 0.01),
    );
    final bottom = tester.getRect(fades.last);
    expect(bottom.top, greaterThanOrEqualTo(area.bottom - 0.01));
    expect(bottom.bottom, greaterThanOrEqualTo(panel(tester).bottom));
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
    final button = find.ancestor(
      of: find.byWidgetPredicate(
        (widget) => widget is LineIcon && widget.icon == LineIcons.hideKeyboard,
      ),
      matching: find.byType(IconButton),
    );

    testWidgets('キーボードを開いている間だけ出て、ほかの配置を動かさない', (tester) async {
      usePhoneScreen(tester);
      await launch(tester, pages: ['A', 'B']);
      expect(button, findsNothing);

      /// パネルの左上を基準にした、各部品の位置。
      List<Rect> layout() => [
        for (final finder in [
          find.byType(MemoPanel),
          for (final tooltip in ['コピー', 'ページを削除', '検索', '設定', '新しいページ'])
            find.byTooltip(tooltip),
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
      testWidgets('幅 $width で、ボタンの端に触れても閉じる', (tester) async {
        usePhoneScreen(tester);
        tester.view.physicalSize = Size(width, 844);
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await launch(tester, pages: ['A', 'B']);
        expect(isEditing(tester), isTrue);
        expect(tester.testTextInput.isVisible, isTrue);

        final rect = tester.getRect(button);
        expect(rect.width, greaterThanOrEqualTo(40));
        expect(rect.height, pillHeight);
        expect(panel(tester).expandToInclude(rect), panel(tester));
        expect(rect.overlaps(tester.getRect(find.byTooltip('設定'))), isFalse);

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

  group('広告', () {
    const ad = Key('ad');

    Future<int Function()> launchWithAd(WidgetTester tester) async {
      usePhoneScreen(tester);
      tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings.load(prefs);
      addTearDown(settings.dispose);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: memoTheme(Brightness.light, AccentColor.vermilion),
          home: MemoPage(
            prefs: prefs,
            settings: settings,
            banner: GestureDetector(
              key: ad,
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox(width: 320, height: 50),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return () => taps;
    }

    void showKeyboard(WidgetTester tester, double height) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      tester.view.padding = FakeViewPadding(
        top: 47,
        bottom: height > 34 ? 0 : 34 - height,
      );
    }

    testWidgets('キーボードを開いている間は隠し、触れても反応しない', (tester) async {
      final taps = await launchWithAd(tester);
      final rest = tester.getRect(find.byKey(ad));
      expect(rest.bottom, 844 - 34);
      expect(panel(tester).bottom, rest.top - 14);
      await tester.tapAt(rest.center);
      expect(taps(), 1);

      showKeyboard(tester, 336);
      await tester.pumpAndSettle();
      // ピルはキーボードのすぐ上に付き、広告の分の隙間を残さない。
      expect(panel(tester).bottom, 844 - 336 - 14);
      expect(
        tester
            .widget<Visibility>(
              find.ancestor(
                of: find.byKey(ad),
                matching: find.byType(Visibility),
              ),
            )
            .visible,
        isFalse,
      );
      expect(find.byKey(ad).hitTestable(), findsNothing);
      await tester.tapAt(rest.center);
      expect(taps(), 1);

      showKeyboard(tester, 0);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(ad)), rest);
      expect(find.byKey(ad).hitTestable(), findsOneWidget);
    });

    testWidgets('キーボードの開け閉めの途中で、ピルが行き過ぎたり跳ねたりしない', (tester) async {
      await launchWithAd(tester);
      final rest = panel(tester).bottom;
      var last = rest;
      for (var height = 0.0; height <= 336; height += 12) {
        showKeyboard(tester, height);
        await tester.pump();
        final bottom = panel(tester).bottom;
        expect(last - bottom, inInclusiveRange(0, 12));
        last = bottom;
      }
      expect(last, 844 - 336 - 14);
    });
  });

  testWidgets('パネルに触れても、後ろの本文には届かない', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: [long]);
    final scroll = scrollOf(tester)..jumpTo(0);
    await tester.pump();
    final selection = controllerOf(tester).selection;
    // 文字数の表示のあたり。
    final spot = panel(tester).center;
    await tester.tapAt(spot);
    await tester.pumpAndSettle();
    // ピルの横の余白でも同じ。
    await tester.tapAt(panel(tester).centerLeft - const Offset(6, 0));
    await tester.dragFrom(spot, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(controllerOf(tester).selection, selection);
    expect(scroll.offset, 0);
  }, variant: mobile);

  testWidgets('ピルのすぐ上から、本文を送れる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: [long]);
    final scroll = scrollOf(tester)..jumpTo(0);
    await tester.pump();
    await tester.dragFrom(
      panel(tester).topCenter - const Offset(0, 14),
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
