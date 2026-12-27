import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_banner.dart';
import 'ad_consent.dart';
import 'app_settings.dart';
import 'memo_page.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 最初のフレームから保存済みのメモを表示するため、先に読み込んでおく。
  final prefs = await SharedPreferences.getInstance();
  runApp(SuguMemoApp(prefs: prefs));
}

class SuguMemoApp extends StatefulWidget {
  const SuguMemoApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<SuguMemoApp> createState() => _SuguMemoAppState();
}

class _SuguMemoAppState extends State<SuguMemoApp> {
  late final _settings = AppSettings.load(widget.prefs);
  final _consent = AdConsent(createConsentPlatform());

  @override
  void dispose() {
    _settings.dispose();
    _consent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, home) => MaterialApp(
        title: 'さらメモ',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ja'),
        supportedLocales: const [Locale('ja')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: memoTheme(Brightness.light, _settings.accent),
        darkTheme: memoTheme(Brightness.dark, _settings.accent),
        themeMode: _settings.appearance,
        home: home,
      ),
      child: MemoPage(
        prefs: widget.prefs,
        settings: _settings,
        consent: _consent,
        banner: ConsentPrompter(
          consent: _consent,
          child: AdBanner(consent: _consent),
        ),
      ),
    );
  }
}
