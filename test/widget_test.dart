import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sugu_memo/ad_banner.dart';
import 'package:sugu_memo/ad_banner_web.dart' as web;
import 'package:sugu_memo/main.dart';
import 'package:sugu_memo/memo_page.dart';

void main() {
  Future<SharedPreferences> launch(WidgetTester tester, {String? saved}) async {
    SharedPreferences.setMockInitialValues({memoKey: ?saved});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(SuguMemoApp(prefs: prefs));
    await tester.pump();
    return prefs;
  }

  testWidgets('起動時に入力欄へフォーカスしキーボードを開く', (tester) async {
    await launch(tester);

    expect(find.text('メモを入力'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('保存済みのメモを復元しカーソルを末尾に置く', (tester) async {
    const saved = '牛乳を買う\n電話する';
    await launch(tester, saved: saved);

    final state = tester.state<EditableTextState>(find.byType(EditableText));
    expect(state.textEditingValue.text, saved);
    expect(
      state.textEditingValue.selection,
      const TextSelection.collapsed(offset: saved.length),
    );
  });

  testWidgets('入力が止まってから自動保存する', (tester) async {
    final prefs = await launch(tester);

    await tester.enterText(find.byType(TextField), 'こんにちは');
    expect(prefs.getString(memoKey), isNull);

    await tester.pump(saveDelay);
    expect(prefs.getString(memoKey), 'こんにちは');
  });

  testWidgets('全文を消した状態も保存する', (tester) async {
    final prefs = await launch(tester, saved: '古いメモ');

    await tester.enterText(find.byType(TextField), '');
    await tester.pump(saveDelay);
    expect(prefs.getString(memoKey), '');
  });

  testWidgets('アプリを離れるときは待たずに保存する', (tester) async {
    final prefs = await launch(tester);

    await tester.enterText(find.byType(TextField), '途中');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(prefs.getString(memoKey), '途中');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('広告がないときは高さを確保しない', (tester) async {
    await launch(tester);

    expect(tester.getSize(find.byType(AdBanner)).height, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Web プレビューでは広告の代替を 50px で表示する', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Column(children: [web.AdBanner()])),
      ),
    );

    expect(tester.getSize(find.byType(web.AdBanner)).height, 50);
    expect(find.text('広告エリア（Webプレビューでは表示されません）'), findsOneWidget);
  });
}
