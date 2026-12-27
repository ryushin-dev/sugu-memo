import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sugu_memo/app_settings.dart';
import 'package:sugu_memo/line_icon.dart';
import 'package:sugu_memo/main.dart';
import 'package:sugu_memo/memo_card.dart';
import 'package:sugu_memo/memo_panel.dart';
import 'package:sugu_memo/memo_toolbar.dart';
import 'package:sugu_memo/settings_sheet.dart';
import 'package:sugu_memo/swipe_delete.dart';
import 'package:sugu_memo/theme.dart';

import 'helpers.dart';

void main() {
  final gear = find.byTooltip('設定');

  ColorScheme colorsOf(WidgetTester tester) =>
      Theme.of(tester.element(currentField(tester))).colorScheme;

  Future<void> open(WidgetTester tester) async {
    await tester.tap(gear);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsOneWidget);
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('はじめは朱色で、端末の外観に合わせる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester);
    expect(colorsOf(tester).primary, AccentColor.vermilion.light);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
    expect(find.byType(SettingsSheet), findsNothing);
    expect(prefs.containsKey(accentKey), isFalse);
    expect(prefs.containsKey(appearanceKey), isFalse);
  });

  testWidgets('色を選ぶとすぐ反映し、保存する', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester, pages: ['A']);
    await open(tester);
    for (final accent in AccentColor.values.reversed) {
      await choose(tester, accent.label);
      // シートは開いたまま、後ろの画面にも反映される。
      expect(find.byType(SettingsSheet), findsOneWidget);
      expect(colorsOf(tester).primary, accent.light);
      expect(prefs.getString(accentKey), accent.name);
    }
    expect(savedPages(prefs), ['A']);
  });

  testWidgets('外観を選ぶとすぐ反映し、保存する', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester);
    await open(tester);
    await choose(tester, 'ダーク');
    expect(colorsOf(tester).brightness, Brightness.dark);
    expect(
      Theme.of(tester.element(find.byType(SettingsSheet))).brightness,
      Brightness.dark,
    );
    expect(prefs.getString(appearanceKey), 'dark');

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await choose(tester, 'ライト');
    expect(colorsOf(tester).brightness, Brightness.light);
    await choose(tester, 'システム');
    expect(colorsOf(tester).brightness, Brightness.dark);
    expect(prefs.getString(appearanceKey), 'system');
  });

  testWidgets('起動し直しても、選んだ設定が最初のフレームから残る', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester);
    await open(tester);
    await choose(tester, AccentColor.green.label);
    await choose(tester, 'ダーク');

    await tester.pumpWidget(const SizedBox());
    await prefs.reload();
    await tester.pumpWidget(SuguMemoApp(prefs: prefs));
    expect(colorsOf(tester).primary, AccentColor.green.dark);
    expect(colorsOf(tester).brightness, Brightness.dark);
    await tester.pumpAndSettle();
  });

  test('読めない値が入っていても、既定の設定で始める', () async {
    for (final values in <Map<String, Object>>[
      {accentKey: 'unknown', appearanceKey: ''},
      {accentKey: 3, appearanceKey: true},
    ]) {
      SharedPreferences.setMockInitialValues(values);
      final settings = AppSettings.load(await SharedPreferences.getInstance());
      expect(settings.accent, AccentColor.vermilion);
      expect(settings.appearance, ThemeMode.system);
      settings.dispose();
    }
  });

  test('どの色も、紙とパネルの上で見分けられる', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
    }

    for (final accent in AccentColor.values) {
      for (final brightness in Brightness.values) {
        final colors = memoTheme(brightness, accent).colorScheme;
        expect(
          contrast(colors.primary, colors.surfaceContainerLowest),
          greaterThan(4.5),
          reason: '$accent $brightness',
        );
        // ピルの上では、小さなページ番号にも使う。
        expect(
          contrast(colors.primary, colors.surfaceContainer),
          greaterThan(4),
          reason: '$accent $brightness',
        );
        expect(
          contrast(colors.inversePrimary, colors.inverseSurface),
          greaterThan(4.5),
          reason: '$accent $brightness',
        );
      }
    }
  });

  testWidgets('書いている途中で開いて閉じると、続きを書ける', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B'], current: 1);
    expect(isEditing(tester), isTrue);
    await open(tester);
    expect(isEditing(tester), isFalse);
    await tester.tapAt(const Offset(195, 100));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSheet), findsNothing);
    expect(isEditing(tester), isTrue);
    expect(currentText(tester), 'B');
  });

  testWidgets('歯車の上からでも、横になぞればめくれる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['A', 'B'], current: 1);
    await tester.timedDragFrom(
      tester.getCenter(gear),
      const Offset(240, 0),
      const Duration(milliseconds: 250),
    );
    await tester.pumpAndSettle();
    expect(currentText(tester), 'A');
    expect(find.byType(SettingsSheet), findsNothing);
  });

  testWidgets('読み上げでも、選んでいる色が分かる', (tester) async {
    usePhoneScreen(tester);
    final handle = tester.ensureSemantics();
    await launch(tester);
    await open(tester);
    for (final accent in AccentColor.values) {
      expect(
        tester.getSemantics(find.text(accent.label)),
        isSemantics(
          label: accent.label,
          isChecked: accent == AccentColor.vermilion,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
    }
    handle.dispose();
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 3.0),
    (const Size(844, 390), 3.0),
    (const Size(1194, 834), 1.0),
  ]) {
    testWidgets('$size・文字 $scale 倍でも、最後の項目まで選べる', (tester) async {
      usePhoneScreen(tester);
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await launch(tester, pages: ['A']);
      expect(
        tester.getSize(
          find.ancestor(of: gear, matching: find.byType(IconButton)),
        ),
        const Size(42, 52),
      );
      await open(tester);
      await choose(tester, AccentColor.gray.label);
      await tester.ensureVisible(find.text('ダーク'));
      await tester.pumpAndSettle();
      await choose(tester, 'ダーク');
      expect(colorsOf(tester).primary, AccentColor.gray.dark);
      expect(tester.takeException(), isNull);
    });
  }

  group('本文の領域', () {
    for (final width in [320.0, 375.0, 390.0, 430.0]) {
      testWidgets('幅 $width で、紙は画面いっぱいで、ピルだけが浮く', (tester) async {
        usePhoneScreen(tester);
        tester.view.physicalSize = Size(width, 844);
        tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
        tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
        await launch(tester, pages: ['A', '行\n' * 80, 'C'], current: 1);
        final card = tester.getRect(
          find.ancestor(
            of: currentField(tester),
            matching: find.byType(MemoCard),
          ),
        );
        expect(card.left, closeTo(0, 0.01));
        expect(card.right, closeTo(width, 0.01));
        expect(card.top, 47);
        expect(card.bottom, 844 - 34);

        final area = textArea(tester);
        expect(area.left, closeTo(width < 360 ? 28 : 36, 0.01));
        expect(width - area.right, closeTo(area.left, 0.01));
        expect(area.top - 47, inInclusiveRange(16, 24));

        final panel = tester.getRect(find.byType(MemoPanel));
        expect(panel.left, closeTo(width < 360 ? 12 : 20, 0.01));
        expect(width - panel.right, closeTo(panel.left, 0.01));
        expect(panel.height, 52);
        expect(card.bottom - panel.bottom, 14);
        expect(panel.top - area.bottom, inInclusiveRange(4, 12));
      });
    }

    testWidgets('広い画面では、行の長さとピルの幅を抑えて中央に置く', (tester) async {
      usePhoneScreen(tester);
      tester.view.physicalSize = const Size(1194, 834);
      await launch(tester, pages: ['A']);
      final area = textArea(tester);
      expect(area.width, lessThanOrEqualTo(maxContentWidth));
      expect(area.center.dx, closeTo(597, 0.01));
      final panel = tester.getRect(find.byType(MemoPanel));
      expect(panel.width, maxPillWidth);
      expect(panel.center.dx, closeTo(597, 0.01));
    });

    testWidgets('削除の表示は、広い画面ではピルと幅を揃え、向きを変えても収まる', (tester) async {
      usePhoneScreen(tester);
      tester.view.physicalSize = const Size(1376, 1032);
      await launch(tester, pages: ['A', 'B']);
      tester.widget<MemoToolbar>(find.byType(MemoToolbar)).onDelete!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      Rect bar() => tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byWidgetPredicate(
                (widget) => widget is Material && widget.color != null,
              ),
            )
            .first,
      );
      for (final size in const [Size(1376, 1032), Size(1032, 1376)]) {
        tester.view.physicalSize = size;
        await tester.pump();
        final panel = tester.getRect(find.byType(MemoPanel));
        expect(bar().left, closeTo(panel.left, 0.01));
        expect(bar().right, closeTo(panel.right, 0.01));
        expect(bar().bottom, lessThan(panel.top));
      }
      // iPad の画面分割などで狭くなっても、左右の余白を残して収まる。
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      expect(bar().left, 20);
      expect(bar().right, 370);
      expect(tester.takeException(), isNull);
    });
  });

  for (final accent in AccentColor.values) {
    testWidgets('カーソル・ページ位置・＋が、選んだ${accent.label}になる', (tester) async {
      usePhoneScreen(tester);
      await launch(
        tester,
        pages: ['A', 'B', 'C'],
        values: {accentKey: accent.name},
      );
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: currentField(tester),
                matching: find.byType(EditableText),
              ),
            )
            .cursorColor,
        accent.light,
      );
      expect(
        tester.widget<Text>(find.text('1 / 3')).style!.color,
        accent.light,
      );
      final plus = find.byWidgetPredicate(
        (widget) => widget is LineIcon && widget.icon == LineIcons.plus,
      );
      expect(IconTheme.of(tester.element(plus)).color, accent.light);
    });
  }

  testWidgets('本文も操作部分も、iOS のシステムフォントで表示する', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, pages: ['本文']);

    // 書体の指定がないか、Flutter が iOS のシステムフォントを指す名前だけを使う。
    void expectSystemFont(TextStyle style, String reason) {
      expect(
        style.fontFamily,
        anyOf(isNull, 'CupertinoSystemText', 'CupertinoSystemDisplay'),
        reason: reason,
      );
      expect(style.fontFamilyFallback, anyOf(isNull, isEmpty), reason: reason);
    }

    void expectAllSystemFont(List<String> labels) {
      for (final label in labels) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      for (final editable in tester.widgetList<EditableText>(
        find.byType(EditableText),
      )) {
        expectSystemFont(editable.style, '入力欄');
      }
      final texts = find.descendant(
        of: find.byType(Text),
        matching: find.byType(RichText),
      );
      for (final text in tester.widgetList<RichText>(texts)) {
        // アイコンは専用のフォントで描くので除く。
        final style = text.text.style!;
        if (style.fontFamily?.contains('Icons') ?? false) continue;
        expectSystemFont(style, text.text.toPlainText());
      }
    }

    expectAllSystemFont(['2文字', '1 / 1']);

    await tester.tap(find.byTooltip('検索'));
    await tester.pumpAndSettle();
    expectAllSystemFont(['閉じる', 'すべてのページから探す']);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    unawaited(confirmDelete(tester.element(find.byType(MemoPanel)), '本文'));
    await tester.pumpAndSettle();
    expectAllSystemFont(['このページを削除しますか？', 'キャンセル', '削除']);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('ページを削除'));
    await tester.pumpAndSettle();
    expectAllSystemFont(['ページを削除しました', '元に戻す']);

    await open(tester);
    expectAllSystemFont(['設定', '外観', 'ライト']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('キーボードを開いても、本文が 14 行見える', (tester) async {
    usePhoneScreen(tester);
    tester.view.padding = const FakeViewPadding(top: 47);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await launch(tester, pages: ['行\n' * 80]);
    expect(textArea(tester).height / (17 * 1.5), greaterThanOrEqualTo(14));
  });

  testWidgets('ステータスバーの文字の色も、選んだ外観に合わせる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, values: {appearanceKey: 'dark'});
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
  });
}
