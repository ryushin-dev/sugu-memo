import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sugu_memo/app_settings.dart';
import 'package:sugu_memo/main.dart';
import 'package:sugu_memo/memo_card.dart';
import 'package:sugu_memo/memo_panel.dart';
import 'package:sugu_memo/settings_sheet.dart';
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

  testWidgets('はじめはアンバーで、端末の外観に合わせる', (tester) async {
    usePhoneScreen(tester);
    final prefs = await launch(tester);
    expect(colorsOf(tester).primary, AccentColor.amber.light);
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
      expect(settings.accent, AccentColor.amber);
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
          greaterThan(3),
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
          isChecked: accent == AccentColor.amber,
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
        size.width < 380 ? const Size(43.2, 44) : const Size.square(44),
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
        expect(area.left, closeTo(20, 0.01));
        expect(width - area.right, closeTo(20, 0.01));
        expect(area.top - 47, inInclusiveRange(8, 16));

        final panel = tester.getRect(find.byType(MemoPanel));
        expect(panel.left, closeTo(12, 0.01));
        expect(width - panel.right, closeTo(12, 0.01));
        expect(panel.height, 44);
        expect(card.bottom - panel.bottom, 8);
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
  });

  testWidgets('ステータスバーの文字の色も、選んだ外観に合わせる', (tester) async {
    usePhoneScreen(tester);
    await launch(tester, values: {appearanceKey: 'dark'});
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
  });
}
