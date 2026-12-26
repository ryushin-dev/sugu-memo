import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 見つかったページ。
class SearchHit {
  const SearchHit({
    required this.index,
    required this.number,
    required this.matches,
    required this.snippet,
  });

  /// 検索対象の並びでの位置。
  final int index;

  /// 何ページ目か。まもなく片付く空のページは数えない。
  final int number;

  /// 本文中で一致した範囲。前から順に並び、重ならない。
  final List<TextRange> matches;

  /// 一致した箇所の周辺を抜き出したもの。
  final List<SnippetPart> snippet;
}

typedef SnippetPart = ({String text, bool matched});

/// 全ページを対象にした検索。
///
/// 大文字と小文字、全角と半角、ひらがなとカタカナは区別しない。空白で区切った
/// 語は、すべてを含むページだけに絞り込む。
class MemoSearch {
  MemoSearch(this._texts);

  final List<String> _texts;

  /// 1 文字打つたびに変換し直さないよう、比較用の本文を残しておく。
  late final List<FoldedText> _folded = [
    for (final text in _texts) FoldedText(text),
  ];

  /// [query] に一致するページを、ページの順に返す。
  List<SearchHit> search(String query) {
    final terms = FoldedText(query).text
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty)
        .toSet();
    if (terms.isEmpty) return const [];

    final hits = <SearchHit>[];
    var number = 0;
    for (var i = 0; i < _texts.length; i++) {
      if (_texts[i].trim().isEmpty) continue;
      number++;
      final found = <List<TextRange>>[];
      for (final term in terms) {
        final ranges = _folded[i].find(term);
        if (ranges.isEmpty) break;
        found.add(ranges);
      }
      if (found.length < terms.length) continue;
      final matches = _merge(found.expand((ranges) => ranges));
      hits.add(
        SearchHit(
          index: i,
          number: number,
          matches: matches,
          snippet: _snippet(_texts[i], found, matches),
        ),
      );
    }
    return hits;
  }
}

/// 日本語入力の変換中に、打ちかけのローマ字を除いた検索語を返す。
///
/// 「かいm」のような途中の状態で、結果が一瞬消えてしまうのを防ぐ。
String queryOf(TextEditingValue value) {
  final composing = value.composing;
  if (!value.isComposingRangeValid || composing.isCollapsed) return value.text;
  final typed = composing.textInside(value.text);
  return composing.textBefore(value.text) +
      typed.replaceFirst(_unfinishedRomaji, '') +
      composing.textAfter(value.text);
}

final _unfinishedRomaji = RegExp(r'(?<=[ぁ-ゖァ-ヺー一-龠々])[a-zA-Zａ-ｚＡ-Ｚ]+$');

/// 表記の違いをそろえた文字列。元の文字列での位置も引ける。
class FoldedText {
  factory FoldedText(String source) {
    final units = <int>[];
    final starts = <int>[];
    final ends = <int>[];
    var offset = 0;
    for (final rune in source.runes) {
      final start = offset;
      offset += rune > 0xFFFF ? 2 : 1;
      // 「ｶﾞ」のように濁点が分かれた文字は、直前の文字と合わせて 1 文字にする。
      if (units.isNotEmpty && ends.last == start) {
        final voiced = _voice(units.last, rune);
        if (voiced != null) {
          units.last = voiced;
          ends.last = offset;
          continue;
        }
      }
      // 小文字にすると長さが変わる文字があるため、1 単位ずつ元の位置を残す。
      for (final unit in _fold(rune).codeUnits) {
        units.add(unit);
        starts.add(start);
        ends.add(offset);
      }
    }
    return FoldedText._(String.fromCharCodes(units), starts, ends);
  }

  const FoldedText._(this.text, this._starts, this._ends);

  final String text;
  final List<int> _starts;
  final List<int> _ends;

  /// そろえ済みの [term] がある範囲を、元の文字列での位置で返す。
  List<TextRange> find(String term) {
    final ranges = <TextRange>[];
    var at = text.indexOf(term);
    while (at >= 0) {
      final next = at + term.length;
      ranges.add(TextRange(start: _starts[at], end: _ends[next - 1]));
      at = text.indexOf(term, next);
    }
    return ranges;
  }

  static String _fold(int rune) {
    var code = rune;
    if (code >= 0xFF01 && code <= 0xFF5E) {
      code -= 0xFEE0; // 全角の英数字と記号
    } else if (code >= 0xFF61 && code <= 0xFF9D) {
      code = _halfWidthKana.codeUnitAt(code - 0xFF61);
    } else if (code == 0x3000) {
      code = 0x20; // 全角の空白
    } else if (code == 0x301C) {
      code = 0x7E; // 「〜」。全角の「～」とそろえる
    } else if ((code >= 0x30A1 && code <= 0x30F6) ||
        code == 0x30FD ||
        code == 0x30FE) {
      code -= 0x60; // カタカナ
    }
    return String.fromCharCode(code).toLowerCase();
  }

  /// U+FF61 から U+FF9D までの半角カナに対応する文字。
  static const _halfWidthKana =
      '。「」、・をぁぃぅぇぉゃゅょっーあいうえおかきくけこさしすせそ'
      'たちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわん';

  static const _plain = 'うかきくけこさしすせそたちつてとはひふへほゝ';
  static const _voiced = 'ゔがぎぐげござじずぜぞだぢづでどばびぶべぼゞ';
  static const _halfVoicedPlain = 'はひふへほ';
  static const _halfVoiced = 'ぱぴぷぺぽ';

  static int? _voice(int base, int mark) {
    final (from, to) = switch (mark) {
      0x3099 || 0xFF9E => (_plain, _voiced),
      0x309A || 0xFF9F => (_halfVoicedPlain, _halfVoiced),
      _ => ('', ''),
    };
    final i = from.codeUnits.indexOf(base);
    return i < 0 ? null : to.codeUnitAt(i);
  }
}

/// 重なりや隣り合いをまとめ、前から順に並べる。
List<TextRange> _merge(Iterable<TextRange> ranges) {
  final merged = <TextRange>[];
  for (final range
      in ranges.toList()..sort((a, b) => a.start.compareTo(b.start))) {
    if (merged.isNotEmpty && range.start <= merged.last.end) {
      merged.last = TextRange(
        start: merged.last.start,
        end: math.max(merged.last.end, range.end),
      );
    } else {
      merged.add(range);
    }
  }
  return merged;
}

/// 抜粋で、一致した箇所の前に残す文字数。1 行目に必ず一致が見える長さにする。
const _lead = 10;

/// 一致した箇所より後ろに残す文字数。はみ出した分は表示する側で省く。
const _tail = 80;

/// 複数の語がこの範囲に収まっていれば、ひと続きに抜き出す。
const _span = 30;

/// なるべく多くの語が近くにそろう箇所を選び、入りきらない語は別に抜き出してつなぐ。
List<SnippetPart> _snippet(
  String text,
  List<List<TextRange>> found,
  List<TextRange> matches,
) {
  var anchor = matches.first;
  var near = <TextRange>[];
  final next = List.filled(found.length, 0);
  for (final match in matches) {
    final here = <TextRange>[];
    for (var i = 0; i < found.length; i++) {
      while (next[i] < found[i].length &&
          found[i][next[i]].start < match.start) {
        next[i]++;
      }
      if (next[i] == found[i].length) continue;
      final range = found[i][next[i]];
      if (range.end <= math.max(match.end, match.start + _span)) {
        here.add(range);
      }
    }
    if (here.length > near.length) {
      anchor = match;
      near = here;
    }
    if (near.length == found.length) break;
  }

  final far = [
    for (final ranges in found)
      if (!ranges.any(near.contains)) ranges.first,
  ];
  final nearEnd = near.fold(anchor.end, (end, r) => math.max(end, r.end));
  final windows = _merge([
    _window(text, anchor.start, nearEnd, far.isEmpty ? _tail : _lead),
    for (final range in far) _window(text, range.start, range.end, _lead),
  ]);

  final parts = <SnippetPart>[];
  void add(int start, int end, {bool matched = false}) {
    if (start >= end) return;
    final part = text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ');
    parts.add((text: part, matched: matched));
  }

  for (final (i, window) in windows.indexed) {
    // 行の頭から抜き出したときは、途中で切った印をつけない。
    if (i > 0 || (window.start > 0 && text[window.start - 1] != '\n')) {
      parts.add((text: '…', matched: false));
    }
    var at = window.start;
    for (final match in matches) {
      if (match.end <= window.start) continue;
      if (match.start >= window.end) break;
      final start = math.max(match.start, window.start);
      final end = math.min(match.end, window.end);
      add(at, start);
      add(start, end, matched: true);
      at = end;
    }
    add(at, window.end);
  }
  if (text.substring(windows.last.end).trim().isNotEmpty) {
    parts.add((text: '…', matched: false));
  }
  return parts;
}

/// [start] から [end] までに前後の文字を加えた範囲。前は行の頭までにとどめる。
TextRange _window(String text, int start, int end, int tail) {
  var from = math.max(0, start - _lead);
  final line = text.substring(from, start).lastIndexOf('\n');
  if (line >= 0) from += line + 1;
  final to = math.min(text.length, end + tail);
  // 絵文字などを途中で切らない。
  return TextRange(
    start: CharacterRange.at(text, from).stringBeforeLength,
    end: text.length - CharacterRange.at(text, to).stringAfterLength,
  );
}
