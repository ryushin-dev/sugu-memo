import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_banner.dart';
import 'memo_page.dart';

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
      title: 'すぐメモ',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ja'),
      supportedLocales: const [Locale('ja')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.amber)),
      darkTheme: ThemeData(
        colorScheme: .fromSeed(
          seedColor: Colors.amber,
          brightness: Brightness.dark,
        ),
      ),
      home: MemoPage(prefs: prefs, banner: const AdBanner()),
    );
  }
}
