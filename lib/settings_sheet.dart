import 'package:material_ui/material_ui.dart';

import 'ad_consent.dart';
import 'app_settings.dart';
import 'theme.dart';

/// 設定のシートを下から開く。選んだ内容は、開いたまま後ろの画面にも反映される。
Future<void> showSettingsSheet(
  BuildContext context,
  AppSettings settings, {
  AdConsent? consent,
}) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    // 低い画面でも、必要な高さまで広げられるようにする。
    isScrollControlled: true,
    useSafeArea: true,
    // 色を選びながら後ろの紙の変化も見えるよう、確認のときより薄くする。
    barrierColor: Colors.black.withValues(alpha: dark ? 0.4 : 0.2),
    // 開いたまま外観を変えられるので、面の色はシートの中で塗る。
    backgroundColor: Colors.transparent,
    elevation: 0,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (_) => SettingsSheet(settings: settings, consent: consent),
  );
}

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key, required this.settings, this.consent});

  final AppSettings settings;
  final AdConsent? consent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        side: colors.brightness == Brightness.dark
            ? BorderSide(color: colors.outlineVariant)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: ListenableBuilder(
            listenable: Listenable.merge([settings, consent]),
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.onSurfaceVariant.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(
                    '設定',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const _Heading('テーマカラー'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final accent in AccentColor.values)
                      Expanded(
                        child: _Swatch(
                          accent: accent,
                          selected: accent == settings.accent,
                          onTap: () => settings.accent = accent,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                const _Heading('外観'),
                const SizedBox(height: 8),
                _AppearancePicker(settings: settings),
                // 同意が必要な地域でだけ、あとから変えられるようにする。
                if (consent case final consent?
                    when consent.privacyOptionsRequired) ...[
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: consent.showPrivacyOptions,
                    child: const Text('広告のプライバシー設定'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          letterSpacing: 0.4,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 色の見本。選んでいる色は、輪で囲んでチェックを重ねる。
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final AccentColor accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = accent.of(colors.brightness);
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? color : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: color,
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: colors.surfaceContainerLowest,
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 4),
                // 狭い画面や大きな文字でも、隣の色の名前と重ならないようにする。
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    accent.label,
                    style: TextStyle(
                      fontSize: 11,
                      color: selected
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppearancePicker extends StatelessWidget {
  const _AppearancePicker({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SegmentedButton<ThemeMode>(
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          textStyle: const TextStyle(fontSize: 14),
          foregroundColor: colors.onSurfaceVariant,
          selectedForegroundColor: colors.onSurface,
          selectedBackgroundColor: colors.primary.withValues(alpha: 0.2),
          side: BorderSide(color: colors.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(panelRadius),
          ),
        ),
        segments: const [
          ButtonSegment(value: ThemeMode.system, label: Text('システム')),
          ButtonSegment(value: ThemeMode.light, label: Text('ライト')),
          ButtonSegment(value: ThemeMode.dark, label: Text('ダーク')),
        ],
        selected: {settings.appearance},
        onSelectionChanged: (selection) =>
            settings.appearance = selection.single,
      ),
    );
  }
}
