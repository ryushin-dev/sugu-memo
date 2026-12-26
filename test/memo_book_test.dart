import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sugu_memo/memo_book.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> prefsWith(Map<String, Object> values) {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  Future<MemoBook> open(List<String> pages, {int current = 0}) async {
    return MemoBook.load(
      await prefsWith({
        bookKey: jsonEncode({'pages': pages, 'current': current}),
      }),
    );
  }

  List<String> texts(MemoBook book) => [for (final m in book.pages) m.text];

  test('初回は空のページが 1 枚だけある', () async {
    final book = MemoBook.load(await prefsWith({}));
    expect(texts(book), ['']);
    expect(book.current, 0);
  });

  test('v1 のメモを 1 ページ目へ移し、保存後に古いデータを片付ける', () async {
    final prefs = await prefsWith({legacyMemoKey: '牛乳\n卵'});
    final book = MemoBook.load(prefs);
    expect(texts(book), ['牛乳\n卵', '']);
    expect(book.current, 0);
    expect(prefs.getString(legacyMemoKey), '牛乳\n卵');

    expect(await book.save(), isTrue);
    expect(prefs.containsKey(legacyMemoKey), isFalse);
    expect(texts(MemoBook.load(prefs)), ['牛乳\n卵', '']);
  });

  test('新旧のデータが両方あるときは、どちらも失わない', () async {
    final book = jsonEncode({
      'pages': ['A', 'B'],
      'current': 1,
    });
    var prefs = await prefsWith({bookKey: book, legacyMemoKey: '古いメモ'});
    expect(texts(MemoBook.load(prefs)), ['古いメモ', 'A', 'B', '']);

    // 移行の直後に中断し、古いデータだけ消し残した場合は重複させない。
    prefs = await prefsWith({bookKey: book, legacyMemoKey: 'A'});
    final reopened = MemoBook.load(prefs);
    expect(texts(reopened), ['A', 'B', '']);
    expect(reopened.current, 1);
  });

  test('読めないデータは退避してから空で始める', () async {
    for (final broken in ['{壊れた', '[]', '{"pages":[1],"current":0}']) {
      final prefs = await prefsWith({bookKey: broken});
      expect(texts(MemoBook.load(prefs)), ['']);
      expect(prefs.getString(brokenBookKey), broken);
    }
  });

  test('範囲外の位置は末尾に収める', () async {
    expect((await open(['A'], current: 9)).current, 1);
    expect((await open(['A'], current: -1)).current, 0);
  });

  test('空のページは保存せず、位置もその分だけ詰める', () async {
    final prefs = await prefsWith({
      bookKey: jsonEncode({
        'pages': ['A', 'B', 'C'],
        'current': 2,
      }),
    });
    final book = MemoBook.load(prefs);
    book.pages[0].controller.text = ' \n';
    await book.save();
    expect(jsonDecode(prefs.getString(bookKey)!), {
      'pages': ['B', 'C'],
      'current': 1,
    });
  });

  test('変更がなければ書き込まない', () async {
    final book = await open(['A']);
    expect(await book.save(), isTrue);
    expect(await book.save(), isFalse);
  });

  test('書き始めると末尾に空ページが増え、消すと元に戻る', () async {
    final book = await open([]);
    book.pages[0].controller.text = 'A';
    expect(book.updateTail(), isTrue);
    expect(texts(book), ['A', '']);
    book.pages[0].controller.text = '';
    expect(book.updateTail(), isTrue);
    expect(texts(book), ['']);
  });

  test('離れた空ページを片付け、開いているページは変えない', () async {
    final book = await open(['A', 'B', 'C'], current: 2);
    book.pages[0].controller.text = '';
    expect(book.tidy(), isTrue);
    expect(texts(book), ['B', 'C', '']);
    expect(book.currentMemo.text, 'C');
  });

  test('削除したページを位置もカーソルも含めて復元する', () async {
    final book = await open(['A', 'BBB', 'C'], current: 1);
    final memo = book.currentMemo;
    memo.controller.selection = memo.controller.selection.copyWith(
      baseOffset: 1,
      extentOffset: 2,
    );
    final value = memo.controller.value;

    expect(book.deleteCurrent(), isTrue);
    expect(texts(book), ['A', 'C', '']);
    expect(book.currentMemo.text, 'C');

    book.restoreDeleted();
    expect(texts(book), ['A', 'BBB', 'C', '']);
    expect(book.currentMemo.controller.value, value);
  });

  test('最後のメモを削除したら 1 つ前を開く', () async {
    final book = await open(['A', 'B'], current: 1);
    book.deleteCurrent();
    expect(book.currentMemo.text, 'A');
    book.deleteCurrent();
    expect(texts(book), ['']);
    expect(book.deleteCurrent(), isFalse);
    book.restoreDeleted();
    expect(texts(book), ['A', 'B', '']);
  });

  test('途中の空ページを削除すると 1 つ前を開き、元に戻せる', () async {
    final book = await open(['A', 'B', 'C'], current: 1);
    book.currentMemo.controller.text = ' \n';
    final memo = book.currentMemo;
    expect(book.deleteCurrent(), isTrue);
    expect(texts(book), ['A', 'C', '']);
    expect(book.currentMemo.text, 'A');

    book.restoreDeleted();
    expect(texts(book), ['A', ' \n', 'C', '']);
    expect(book.currentMemo, same(memo));
  });

  test('先頭の空ページを削除すると次を開く', () async {
    final book = await open(['A', 'B']);
    book.currentMemo.controller.text = '';
    expect(book.deleteCurrent(), isTrue);
    expect(texts(book), ['B', '']);
    expect(book.currentMemo.text, 'B');
  });

  test('末尾の空ページを削除しても新しい空ページがあり、元に戻しても増えない', () async {
    final book = await open(['A', 'B'], current: 2);
    final memo = book.currentMemo;
    expect(book.deleteCurrent(), isTrue);
    expect(texts(book), ['A', 'B', '']);
    expect(book.pages.last, isNot(same(memo)));
    expect(book.currentMemo.text, 'B');

    // 続けてメモも削除し、まとめて戻す。
    book.deleteCurrent();
    expect(texts(book), ['A', '']);
    book.restoreDeleted();
    expect(texts(book), ['A', 'B', '']);
    expect(book.currentMemo, same(memo));
  });

  test('空ページ 1 枚だけなら削除できない', () async {
    final book = await open([]);
    expect(book.canDeleteCurrent, isFalse);
    expect(book.deleteCurrent(), isFalse);
    expect(texts(book), ['']);
    expect(book.deletedCount, 0);
  });

  test('続けて削除したページをまとめて元の並びに戻す', () async {
    final book = await open(['A', 'B', 'C', 'D'], current: 1);
    book
      ..deleteCurrent()
      ..deleteCurrent();
    expect(texts(book), ['A', 'D', '']);
    book.restoreDeleted();
    expect(texts(book), ['A', 'B', 'C', 'D', '']);
    expect(book.current, 1);
  });

  test('削除後に前の空ページが片付いても、復元の位置がずれない', () async {
    final book = await open(['X', 'A', 'B', 'C', 'D'], current: 2);
    book
      ..deleteCurrent()
      ..deleteCurrent();
    expect(texts(book), ['X', 'A', 'D', '']);
    book.pages[0].controller.text = '';
    book.tidy();
    book.restoreDeleted();
    expect(texts(book), ['A', 'B', 'C', 'D', '']);
  });
}
