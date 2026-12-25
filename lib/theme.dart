import 'package:material_ui/material_ui.dart';

/// 紙のメモ帳をイメージした配色。
///
/// 背景(台紙)は `surface`、メモ面(紙)は `surfaceContainerLowest` を使う。
ThemeData memoTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFFB8803A),
        brightness: brightness,
      ).copyWith(
        surface: dark ? const Color(0xFF1B1814) : const Color(0xFFF2EADC),
        surfaceContainerLowest: dark
            ? const Color(0xFF29251F)
            : const Color(0xFFFFFCF5),
        surfaceContainerHighest: dark
            ? const Color(0xFF332E27)
            : const Color(0xFFE6DCCA),
        onSurface: dark ? const Color(0xFFEAE3D6) : const Color(0xFF39322A),
        onSurfaceVariant: dark
            ? const Color(0xFFADA291)
            : const Color(0xFF6B6051),
      );
  return ThemeData(colorScheme: colors);
}
