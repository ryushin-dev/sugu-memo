import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:sugu_memo/memo_search.dart';

void main() {
  List<int> pagesOf(List<String> texts, String query) => [
    for (final hit in MemoSearch(texts).search(query)) hit.index,
  ];

  /// 一致した部分を、元の本文から取り出す。
  List<String> matched(String text, String query) => [
    for (final hit in MemoSearch([text]).search(query))
      for (final range in hit.matches) range.textInside(text),
  ];

  String snippetOf(String text, String query) =>
      MemoSearch([text])
          .search(query)
          .single
          .snippet
          .map((part) => part.matched ? '[${part.text}]' : part.text)
          .join();

  test('ことばの一部で、全ページからページ順に見つける', () {
    const texts = ['牛乳を買う', '電話する', '豆乳と牛乳'];
    expect(pagesOf(texts, '牛乳'), [0, 2]);
    expect(pagesOf(texts, '乳'), [0, 2]);
    expect(pagesOf(texts, '話す'), [1]);
    expect(pagesOf(texts, '卵'), isEmpty);
  });

  test('検索語が空なら何も返さない', () {
    for (final query in ['', ' ', '　', '\t 　']) {
      expect(pagesOf(['A B', ''], query), isEmpty);
    }
  });

  test('空白で区切った語を、すべて含むページに絞る', () {
    const texts = ['牛乳と卵', '卵とパン', '卵\nそして牛乳'];
    expect(pagesOf(texts, '牛乳 卵'), [0, 2]);
    expect(pagesOf(texts, '　卵　牛乳　'), [0, 2]);
    expect(pagesOf(texts, '牛乳 卵 パン'), isEmpty);
  });

  test('大文字と小文字、全角と半角を区別しない', () {
    expect(matched('Flutter ＦＬＵＴＴＥＲ', 'flutter'), ['Flutter', 'ＦＬＵＴＴＥＲ']);
    expect(matched('abc 123', 'ＡＢＣ'), ['abc']);
    expect(matched('１２３円', '123'), ['１２３']);
    expect(matched('10時〜12時', '～１２'), ['〜12']);
  });

  test('ひらがな・カタカナ・半角カナを区別しない', () {
    expect(matched('コーヒー', 'こーひー'), ['コーヒー']);
    expect(matched('こーひー', 'ｺｰﾋｰ'), ['こーひー']);
    expect(matched('ヴァイオリン', 'ゔぁいおりん'), ['ヴァイオリン']);
    expect(matched('ヲンー。、・「」ﾜﾝ', 'わん'), ['ﾜﾝ']);
    expect(
      matched('アイウエオカキクケコサシスセソタチツテトナニヌネノ', 'ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉ'),
      hasLength(1),
    );
    expect(
      matched('ハヒフヘホマミムメモヤユヨラリルレロワン', 'ﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ'),
      hasLength(1),
    );
  });

  test('分かれた濁点も 1 文字として扱い、元の範囲を返す', () {
    expect(matched('朝のﾊﾟﾝとｶﾞﾑ', 'ぱん'), ['ﾊﾟﾝ']);
    expect(matched('朝のﾊﾟﾝとｶﾞﾑ', 'ガム'), ['ｶﾞﾑ']);
    expect(matched('か\u3099っこう', 'がっこう'), ['か\u3099っこう']);
    expect(matched('がっこう', 'かっこう'), isEmpty);
  });

  test('絵文字や、小文字で長さが変わる文字の後ろでも位置がずれない', () {
    expect(matched('👨‍👩‍👧とİの牛乳', '牛乳'), ['牛乳']);
    expect(matched('🍎🍏', '🍏'), ['🍏']);
  });

  test('記号は正規表現として扱わない', () {
    expect(matched('a.b (c)*', '.b (c)*'), ['.b', '(c)*']);
    expect(pagesOf(['abc'], '.*'), isEmpty);
  });

  test('重なる一致はひとつにまとめる', () {
    expect(matched('東京都庁', '東京都 京都庁'), ['東京都庁']);
  });

  test('空のページは、何ページ目かに数えない', () {
    final hit = MemoSearch(['A', ' \n', 'B', '']).search('b').single;
    expect(hit.index, 2);
    expect(hit.number, 2);
  });

  group('抜粋', () {
    test('一致した行の頭から始め、改行は空白にする', () {
      expect(snippetOf('買い物\n・牛乳\n・卵', '牛乳'), '・[牛乳] ・卵');
      expect(snippetOf('買い物', '買い物'), '[買い物]');
    });

    test('長い行では一致の少し前から抜き出す', () {
      final text = '${'あ' * 50}牛乳${'い' * 200}';
      expect(snippetOf(text, '牛乳'), '…${'あ' * 10}[牛乳]${'い' * 80}…');
    });

    test('離れた語はそれぞれ抜き出してつなぐ', () {
      final text = '牛乳${'あ' * 200}卵${'い' * 200}';
      expect(
        snippetOf(text, '卵 牛乳'),
        '[牛乳]${'あ' * 10}…${'あ' * 10}[卵]${'い' * 10}…',
      );
    });

    test('語がそろって出てくる箇所を選ぶ', () {
      final text = '牛乳${'あ' * 100}\n牛乳と卵';
      expect(snippetOf(text, '牛乳 卵'), '[牛乳]と[卵]');
    });

    test('絵文字を途中で切らない', () {
      final text = '${'👨‍👩‍👧' * 20}牛乳${'👨‍👩‍👧' * 40}';
      final snippet = snippetOf(text, '牛乳');
      expect(snippet, startsWith('…👨‍👩‍👧'));
      expect(snippet, endsWith('👨‍👩‍👧…'));
    });
  });

  test('変換中の打ちかけのローマ字は検索語に含めない', () {
    TextEditingValue composing(String text, int start) => TextEditingValue(
      text: text,
      composing: TextRange(start: start, end: text.length),
    );
    expect(queryOf(composing('ぎゅうn', 0)), 'ぎゅう');
    expect(queryOf(composing('牛乳 たｍ', 3)), '牛乳 た');
    expect(queryOf(composing('flutter', 0)), 'flutter');
    expect(queryOf(const TextEditingValue(text: 'ビタミンC')), 'ビタミンC');
  });

  test('大きなメモでもすぐに終わる', () {
    final texts = [for (var i = 0; i < 100; i++) 'あいうえお\n' * 1000];
    final watch = Stopwatch()..start();
    expect(MemoSearch(texts).search('あ お'), hasLength(100));
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
