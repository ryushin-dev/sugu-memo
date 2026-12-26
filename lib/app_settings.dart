import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 選んだテーマカラーの保存キー。値は [AccentColor] の名前。
const accentKey = 'accent_color';

/// 選んだ外観の保存キー。値は [ThemeMode] の名前。
const appearanceKey = 'appearance';

/// テーマカラー(差し色)の候補。
///
/// どれも紙の色になじむよう少しくすませ、明るい紙と暗い紙のそれぞれで
/// 見分けられる濃さにしてある。
enum AccentColor {
  amber('アンバー', Color(0xFFCB8419), Color(0xFFE2A548), Color(0xFFEDB45C)),
  blue('ブルー', Color(0xFF3F74B5), Color(0xFF86B2E8), Color(0xFF94BCEC)),
  green('グリーン', Color(0xFF4A8450), Color(0xFF8CC28A), Color(0xFF9ACB98)),
  pink('ピンク', Color(0xFFC9557C), Color(0xFFF095B0), Color(0xFFF3A3BA)),
  purple('パープル', Color(0xFF8460B8), Color(0xFFBDA0EA), Color(0xFFC7AEEE)),
  gray('グレー', Color(0xFF6E6A66), Color(0xFFB8B1A8), Color(0xFFC4BDB4));

  const AccentColor(this.label, this.light, this.dark, this.inverse);

  final String label;

  /// 明るい画面での色。
  final Color light;

  /// 暗い画面での色。
  final Color dark;

  /// 「元に戻す」など、どちらの画面でも暗い面に載せる文字の色。
  final Color inverse;

  Color of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// 見た目の設定。変えるとすぐに知らせ、端末に保存する。
class AppSettings extends ChangeNotifier {
  /// 読み込み済みの [_prefs] から取り出すだけなので、起動を待たせない。
  AppSettings.load(this._prefs)
    : _accent =
          AccentColor.values.asNameMap()[_prefs.get(accentKey)] ??
          AccentColor.amber,
      _appearance =
          ThemeMode.values.asNameMap()[_prefs.get(appearanceKey)] ??
          ThemeMode.system;

  final SharedPreferences _prefs;

  AccentColor _accent;
  AccentColor get accent => _accent;
  set accent(AccentColor value) {
    if (value == _accent) return;
    _accent = value;
    notifyListeners();
    _prefs.setString(accentKey, value.name).ignore();
  }

  ThemeMode _appearance;
  ThemeMode get appearance => _appearance;
  set appearance(ThemeMode value) {
    if (value == _appearance) return;
    _appearance = value;
    notifyListeners();
    _prefs.setString(appearanceKey, value.name).ignore();
  }
}
