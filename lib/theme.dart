import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';

/// 広い画面でも読みやすい行の長さに収める。
const maxContentWidth = 720.0;

/// 小さい端末の画面の幅か。左右の余白を詰めて、書く幅とボタンの幅を残す。
bool isNarrow(double width) => width < 360;

/// ピルや検索結果などの、面の角の丸み。
const panelRadius = 14.0;

/// アプリ全体に使う明朝体。
///
/// iOS に入っているヒラギノ明朝を名前で指すだけで、フォントは同梱しない。見つからない
/// 端末では、入っていれば Noto Serif を、なければ標準の書体を使う。
/// 総称の `serif` は挙げない。Android では英数字だけが明朝になり、かな漢字と揃わない。
const _minchoFamily = 'Hiragino Mincho ProN';
const _minchoFallback = ['Noto Serif CJK JP', 'Noto Serif JP'];

/// テーマの書体を引き継がない部品(ボタンやダイアログの題など)に、直接渡す明朝体。
const mincho = TextStyle(
  fontFamily: _minchoFamily,
  fontFamilyFallback: _minchoFallback,
);

/// ステータスバーなどを、画面の下端の色 [background] になじませる指定。
SystemUiOverlayStyle systemUiStyle(ThemeData theme, Color background) =>
    (theme.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: background,
        );

/// 検索で一致した文字につける印の色。
Color matchColor(ColorScheme colors) => colors.primary.withValues(
  alpha: colors.brightness == Brightness.dark ? 0.36 : 0.28,
);

/// 紙に重ねる面。影も縁もつけず、紙より少し濃い色だけで見分ける。
BoxDecoration panelDecoration(ColorScheme colors) => BoxDecoration(
  color: colors.surfaceContainer,
  borderRadius: BorderRadius.circular(panelRadius),
);

/// 「紙とインク」の配色。温かい紙の色を全面に敷き、文字は墨の色で書く。
///
/// 差し色は、設定で選んだ [accent] の `primary` だけにし、カーソル・ページ位置・＋など小さな部分に使う
/// (削除の確認だけは `error` の赤)。
/// ほかはすべて温かみのある無彩色に寄せる。
///
/// 紙は `surfaceContainerLowest` で、画面全体に敷く。ピルなど紙に重ねる面は
/// `surfaceContainer`、めくる間や持ち上げたときに紙の外に見える台紙は `surface` を使う。
/// 紙の色は、起動画面にも同じ値を書いている(変えるときは合わせて直す)。
/// - `web/index.html`、`web/manifest.json`
/// - `ios/Runner/Assets.xcassets/LaunchBackground.colorset`
/// - `android/app/src/main/res/values/colors.xml`、`values-night/colors.xml`
ThemeData memoTheme(Brightness brightness, AccentColor accent) {
  final dark = brightness == Brightness.dark;
  Color pick(int light, int darkValue) => Color(dark ? darkValue : light);

  final ink = pick(0xFF35291D, 0xFFEEE3D0);
  final muted = pick(0xFF7D6B54, 0xFFB3A48D);
  final colors =
      ColorScheme.fromSeed(
        seedColor: accent.light,
        brightness: brightness,
      ).copyWith(
        primary: accent.of(brightness),
        surface: pick(0xFFEBDFCA, 0xFF1E1813),
        surfaceContainerLowest: pick(0xFFF5ECDC, 0xFF2B241C),
        surfaceContainer: pick(0xFFEADDC6, 0xFF3A3127),
        surfaceContainerHighest: pick(0xFFEEE3CF, 0xFF342C22),
        onSurface: ink,
        onSurfaceVariant: muted,
        outlineVariant: pick(0xFFD9C9AD, 0xFF4A4033),
        inverseSurface: pick(0xFF35291D, 0xFF4A3F33),
        onInverseSurface: const Color(0xFFF5ECDC),
        inversePrimary: accent.inverse,
        // 削除の確認にだけ使う赤。朱色と見分けられるよう、少し冷たくする。
        error: pick(0xFFA82232, 0xFFF08A88),
      );

  return ThemeData(
    colorScheme: colors,
    fontFamily: _minchoFamily,
    fontFamilyFallback: _minchoFallback,
    splashFactory: NoSplash.splashFactory,
    // パソコンのブラウザでも、触れる範囲を小さくしない。
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.primary,
      selectionColor: colors.primary.withValues(alpha: dark ? 0.32 : 0.24),
      selectionHandleColor: colors.primary,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        fixedSize: const WidgetStatePropertyAll(Size.square(48)),
        iconSize: const WidgetStatePropertyAll(21),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? muted.withValues(alpha: 0.38)
              : muted,
        ),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.pressed)
              ? ink.withValues(alpha: 0.08)
              : states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)
              ? ink.withValues(alpha: 0.04)
              : null,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(panelRadius),
      ),
      contentTextStyle: mincho.copyWith(
        fontSize: 14,
        color: colors.onInverseSurface,
      ),
    ),
  );
}
