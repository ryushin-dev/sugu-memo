import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';

/// 広い画面でも読みやすい行の長さに収める。
const maxContentWidth = 720.0;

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

/// 台紙に置いた紙。暗い画面では影が見えないので、代わりに細い縁で浮かせる。
BoxDecoration paperDecoration(ColorScheme colors, double radius) {
  final dark = colors.brightness == Brightness.dark;
  return BoxDecoration(
    color: colors.surfaceContainerLowest,
    borderRadius: BorderRadius.circular(radius),
    border: dark ? Border.all(color: colors.outlineVariant) : null,
    boxShadow: dark
        ? null
        : const [
            BoxShadow(
              color: Color(0x0F5C4522),
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
  );
}

/// 紙のメモ帳をイメージした配色。
///
/// 差し色は、設定で選んだ [accent] の `primary` だけにし、カーソルや現在位置など小さな部分に使う
/// (削除の確認だけは `error` の赤)。
/// ほかはすべて温かみのある無彩色に寄せる。
///
/// メモ面(紙)は `surfaceContainerLowest` で、画面全体に敷く。めくる間や持ち上げたときに
/// 紙の外に見える台紙と、検索画面の背景は `surface` を使う。
/// 紙の色は、起動画面にも同じ値を書いている(変えるときは合わせて直す)。
/// - `web/index.html`、`web/manifest.json`
/// - `ios/Runner/Assets.xcassets/LaunchBackground.colorset`
/// - `android/app/src/main/res/values/colors.xml`、`values-night/colors.xml`
ThemeData memoTheme(Brightness brightness, AccentColor accent) {
  final dark = brightness == Brightness.dark;
  Color pick(int light, int darkValue) => Color(dark ? darkValue : light);

  final ink = pick(0xFF38332C, 0xFFE8E1D6);
  final muted = pick(0xFF746B5F, 0xFFA0968A);
  final colors =
      ColorScheme.fromSeed(
        seedColor: accent.light,
        brightness: brightness,
      ).copyWith(
        primary: accent.of(brightness),
        surface: pick(0xFFF4F0E9, 0xFF191613),
        surfaceContainerLowest: pick(0xFFFFFDF9, 0xFF27211B),
        surfaceContainerHighest: pick(0xFFEDE8DF, 0xFF1F1B17),
        onSurface: ink,
        onSurfaceVariant: muted,
        outlineVariant: pick(0xFFE6DFD4, 0xFF383229),
        inverseSurface: pick(0xFF38332C, 0xFF3A342C),
        onInverseSurface: const Color(0xFFF4EEE4),
        inversePrimary: accent.inverse,
        // 削除の確認にだけ使う、くすませた赤。
        error: pick(0xFFB3402E, 0xFFE88F7C),
      );

  return ThemeData(
    colorScheme: colors,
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
        iconSize: const WidgetStatePropertyAll(20),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentTextStyle: TextStyle(fontSize: 14, color: colors.onInverseSurface),
    ),
  );
}
