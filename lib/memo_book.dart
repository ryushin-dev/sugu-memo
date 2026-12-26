import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 全ページと、開いていたページの保存キー。
///
/// 1 つのキーにまとめ、ページと位置が食い違った状態で残らないようにする。
const bookKey = 'memo_book';

/// v1(1 画面だけの版)のメモ本文の保存キー。初回起動時に 1 ページ目へ移す。
const legacyMemoKey = 'memo';

/// [bookKey] を読めなかったときに、元の内容を退避するキー。
const brokenBookKey = 'memo_book_broken';

/// メモ 1 ページ分の編集状態。
///
/// ウィジェットの外に持つことで、削除して元に戻したときに本文もカーソル位置も
/// そのまま復元できる。
class Memo {
  Memo([String text = ''])
    : controller = TextEditingController.fromValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        ),
      );

  final Key key = UniqueKey();
  final TextEditingController controller;
  final FocusNode focusNode = FocusNode();
  final ScrollController scrollController = ScrollController();

  String get text => controller.text;
  bool get isBlank => text.trim().isEmpty;

  /// 本文のうち、上から画面の下端までに入っている割合。1 画面に収まれば 1。
  double get seenFraction {
    if (!scrollController.hasClients) return 1;
    final position = scrollController.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) {
      return 1;
    }
    final height = position.maxScrollExtent + position.viewportDimension;
    return ((position.pixels + position.viewportDimension) / height).clamp(
      0.0,
      1.0,
    );
  }

  void dispose() {
    controller.dispose();
    focusNode.dispose();
    scrollController.dispose();
  }
}

/// ページの並びと、その保存・復元を受け持つ。
///
/// 末尾には常に空のページが 1 枚ある。最後のメモの先へめくると新しいページが
/// あるように見えるのは、このページがもともとそこにあるため。
class MemoBook {
  MemoBook.load(this._prefs) {
    final (texts, current) = _read();
    pages.addAll(texts.map(Memo.new));
    pages.add(Memo());
    _current = current.clamp(0, pages.length - 1);
  }

  final SharedPreferences _prefs;
  final List<Memo> pages = [];
  final List<({int index, Memo memo})> _deleted = [];
  String? _lastSaved;

  int _current = 0;
  int get current => _current;
  set current(int index) => _current = index.clamp(0, pages.length - 1);

  Memo get currentMemo => pages[_current];

  /// 元に戻せる削除済みページの数。
  int get deletedCount => _deleted.length;

  (List<String>, int) _read() {
    final (texts, current) = _readBook();
    // v1 のデータは保存後に消すため、まだどのページにもなければ必ず引き継ぐ。
    final legacy = _prefs.getString(legacyMemoKey) ?? '';
    if (legacy.trim().isEmpty || texts.contains(legacy)) {
      return (texts, current);
    }
    return ([legacy, ...texts], 0);
  }

  (List<String>, int) _readBook() {
    final saved = _prefs.getString(bookKey);
    if (saved == null) return (const [], 0);
    try {
      final json = jsonDecode(saved) as Map<String, dynamic>;
      return (
        (json['pages'] as List).cast<String>().toList(),
        json['current'] as int,
      );
    } catch (error) {
      // 例外の文面には本文が含まれることがあるため、種類だけを記録する。
      debugPrint('Saved memos are unreadable: ${error.runtimeType}');
      // 読めない内容を次の保存で上書きして失わないよう、退避しておく。
      _prefs.setString(brokenBookKey, saved).ignore();
      return (const [], 0);
    }
  }

  /// 変更があれば保存する。書き込みに成功したときだけ true を返す。
  Future<bool> save() async {
    // 空のページは保存しない。その分だけ、開いていた位置も詰める。
    final data = jsonEncode({
      'pages': [
        for (final memo in pages)
          if (!memo.isBlank) memo.text,
      ],
      'current': pages.take(_current).where((memo) => !memo.isBlank).length,
    });
    if (data == _lastSaved) return false;
    _lastSaved = data;
    try {
      if (await _prefs.setString(bookKey, data)) {
        // 新しい形式で保存できてから、v1 のデータを片付ける。
        if (_prefs.containsKey(legacyMemoKey)) {
          await _prefs.remove(legacyMemoKey);
        }
        return true;
      }
    } catch (error) {
      debugPrint('Failed to save memos: $error');
    }
    // 次の機会に書き直せるようにする。
    if (_lastSaved == data) _lastSaved = null;
    return false;
  }

  /// 本文の変更に合わせて末尾の空ページを増減する。ページ数が変われば true。
  bool updateTail() {
    if (!pages.last.isBlank) {
      pages.add(Memo());
      return true;
    }
    // 最後のメモを空にしたら、そのページ自身が末尾の空ページになる。
    if (pages.length >= 2 &&
        _current == pages.length - 2 &&
        currentMemo.isBlank) {
      _discard(pages.removeLast());
      return true;
    }
    return false;
  }

  /// 開いているページと末尾を除き、空のページを片付ける。
  bool tidy() {
    var changed = false;
    for (var i = pages.length - 2; i >= 0; i--) {
      if (i == _current || !pages[i].isBlank) continue;
      _discard(pages.removeAt(i));
      if (i < _current) _current--;
      _shiftDeleted(i);
      changed = true;
    }
    return updateTail() || changed;
  }

  /// 開いているページを削除する。空のページなら何もせず false を返す。
  bool deleteCurrent() {
    if (currentMemo.isBlank) return false;
    _deleted.add((index: _current, memo: pages.removeAt(_current)));
    _openNeighbor();
    return true;
  }

  /// 開いている空のページを片付ける。末尾の空ページなら何もせず false を返す。
  ///
  /// 失うものがないので、元に戻す対象にはしない。
  bool removeBlankCurrent() {
    if (!currentMemo.isBlank || _current == pages.length - 1) return false;
    _discard(pages.removeAt(_current));
    _shiftDeleted(_current);
    _openNeighbor();
    return true;
  }

  /// 開いていたページがなくなった後に、続けて開くページを決める。
  void _openNeighbor() {
    // 最後のメモを消したときは、末尾の空ページではなく 1 つ前のメモを開く。
    if (_current == pages.length - 1 && _current > 0) _current--;
    tidy();
  }

  /// 削除したページをすべて元の位置に戻し、そのページを開く。
  void restoreDeleted() {
    if (_deleted.isEmpty) return;
    // 後から消したものほど先に戻すと、それぞれの位置が削除時と一致する。
    for (final (:index, :memo) in _deleted.reversed) {
      _current = math.min(index, pages.length);
      pages.insert(_current, memo);
    }
    _deleted.clear();
    tidy();
  }

  /// 元に戻せる期間が過ぎた削除済みページを手放す。
  void forgetDeleted() {
    for (final (index: _, :memo) in _deleted) {
      _discard(memo);
    }
    _deleted.clear();
  }

  /// [removed] 番目を片付けた分だけ、削除済みページの戻り先をずらす。
  void _shiftDeleted(int removed) {
    var at = removed;
    for (var i = _deleted.length - 1; i >= 0; i--) {
      final (:index, :memo) = _deleted[i];
      if (at < index) {
        _deleted[i] = (index: index - 1, memo: memo);
      } else {
        at++;
      }
    }
  }

  /// 表示中のウィジェットが外れてから破棄する。
  void _discard(Memo memo) {
    WidgetsBinding.instance.addPostFrameCallback((_) => memo.dispose());
  }

  void dispose() {
    for (final memo in pages) {
      memo.dispose();
    }
    for (final (index: _, :memo) in _deleted) {
      memo.dispose();
    }
  }
}
