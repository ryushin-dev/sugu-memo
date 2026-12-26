import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sugu_memo/main.dart';
import 'package:sugu_memo/memo_book.dart';
import 'package:sugu_memo/memo_toolbar.dart';

Future<SharedPreferences> launch(
  WidgetTester tester, {
  List<String>? pages,
  int current = 0,
  Map<String, Object> values = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    if (pages != null)
      bookKey: jsonEncode({'pages': pages, 'current': current}),
    ...values,
  });
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(SuguMemoApp(prefs: prefs));
  await tester.pumpAndSettle();
  return prefs;
}

/// ツールバーが対象にしている、表示中のページの本文。
String currentText(WidgetTester tester) => controllerOf(tester).text;

TextEditingController controllerOf(WidgetTester tester) =>
    tester.widget<MemoToolbar>(find.byType(MemoToolbar)).controller;

/// 表示中のページの入力欄。
Finder currentField(WidgetTester tester) {
  final controller = controllerOf(tester);
  return find.byWidgetPredicate(
    (widget) => widget is TextField && widget.controller == controller,
  );
}

/// 表示中のページで、本文がスクロールする範囲。操作パネルの手前で終わる。
Rect textArea(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: currentField(tester),
    matching: find.byType(EditableText),
  ),
);

bool isEditing(WidgetTester tester) =>
    tester.widget<TextField>(currentField(tester)).focusNode!.hasFocus;

List<String> savedPages(SharedPreferences prefs) =>
    ((jsonDecode(prefs.getString(bookKey)!) as Map)['pages'] as List)
        .cast<String>();

int savedCurrent(SharedPreferences prefs) =>
    (jsonDecode(prefs.getString(bookKey)!) as Map)['current'] as int;

/// 入力欄の上を指でなぞってページをめくる。
Future<void> swipe(WidgetTester tester, {required bool forward}) async {
  await tester.timedDrag(
    find.byType(PageView),
    Offset(forward ? -240 : 240, 0),
    const Duration(milliseconds: 250),
  );
  await tester.pumpAndSettle();
}

/// 既定のテスト画面は横長なので、スマートフォンの縦画面に合わせる。
void usePhoneScreen(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
}
