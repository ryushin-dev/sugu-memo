import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_banner.dart';
import 'memo_page.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 最初のフレームから保存済みのメモを表示するため、先に読み込んでおく。
  final prefs = await SharedPreferences.getInstance();
  runApp(SuguMemoApp(prefs: prefs));
}

class SuguMemoApp extends StatelessWidget {
  const SuguMemoApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ぱらぱらメモ',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ja'),
      supportedLocales: const [Locale('ja')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: memoTheme(Brightness.light),
      darkTheme: memoTheme(Brightness.dark),
      home: MemoPage(prefs: prefs, banner: const AdBanner()),
    );
  }
}
