import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sugu_memo/ad_banner_io.dart';
import 'package:sugu_memo/ad_consent.dart';
import 'package:sugu_memo/app_settings.dart';
import 'package:sugu_memo/memo_page.dart';
import 'package:sugu_memo/settings_sheet.dart';
import 'package:sugu_memo/theme.dart';

import 'helpers.dart';

class FakePlatform implements ConsentPlatform {
  FakePlatform({
    this.formRequired = false,
    this.canRequest = true,
    this.tracking = TrackingPermission.undecided,
    this.answer = TrackingPermission.granted,
    this.privacyOptions = false,
    this.updateError,
    this.formError,
    this.showError,
  });

  bool formRequired;
  bool canRequest;
  TrackingPermission tracking;
  TrackingPermission answer;
  bool privacyOptions;
  Object? updateError;
  Object? formError;
  Object? showError;
  Completer<void>? updating;

  /// 利用者に見える画面を、出した順に並べたもの。
  final shown = <String>[];

  @override
  Future<void> update() async {
    await updating?.future;
    if (updateError case final error?) throw error;
  }

  @override
  Future<bool> isFormRequired() async => formRequired;

  @override
  Future<Future<void> Function()> loadForm() async {
    if (formError case final error?) throw error;
    return () async {
      if (showError case final error?) throw error;
      shown.add('UMP');
      formRequired = false;
      canRequest = true;
    };
  }

  @override
  Future<bool> canRequestAds() async => canRequest;

  @override
  Future<bool> isPrivacyOptionsRequired() async => privacyOptions;

  @override
  Future<void> showPrivacyOptions() async => shown.add('options');

  @override
  Future<TrackingPermission> trackingPermission() async => tracking;

  @override
  Future<TrackingPermission> requestTracking() async {
    shown.add('ATT');
    return tracking = answer;
  }
}

void main() {
  group('同意の流れ', () {
    test('UMP、ATT の順に尋ね、終わるまで広告を出さない', () async {
      final platform = FakePlatform(formRequired: true, canRequest: false);
      final consent = AdConsent(platform);
      await consent.prepare();
      expect(platform.shown, isEmpty);
      expect(consent.needsPrompt, isTrue);
      expect(consent.mode, isNull);

      await consent.prompt();
      expect(platform.shown, ['UMP', 'ATT']);
      expect(consent.mode, AdMode.personalized);

      await consent.prompt();
      expect(platform.shown, ['UMP', 'ATT']);
    });

    test('同意が不要な地域では ATT だけを尋ね、拒否ならパーソナライズしない', () async {
      final platform = FakePlatform(answer: TrackingPermission.denied);
      final consent = AdConsent(platform);
      await consent.prepare();
      expect(consent.mode, isNull);
      await consent.prompt();
      expect(platform.shown, ['ATT']);
      expect(consent.mode, AdMode.nonPersonalized);
    });

    test('2 回目以降は何も尋ねず、通信を待たずに決める', () async {
      final platform = FakePlatform(tracking: TrackingPermission.denied)
        ..updating = Completer();
      final consent = AdConsent(platform);
      final preparing = consent.prepare();
      await pumpEventQueue();
      expect(consent.mode, AdMode.nonPersonalized);
      platform.updating!.complete();
      await preparing;
      expect(consent.needsPrompt, isFalse);
      expect(platform.shown, isEmpty);
    });

    test('ATT がないプラットフォームでは、通常の広告にする', () async {
      final consent = AdConsent(
        FakePlatform(tracking: TrackingPermission.unsupported),
      );
      await consent.prepare();
      expect(consent.needsPrompt, isFalse);
      expect(consent.mode, AdMode.personalized);
    });

    test('情報を得られなくても ATT は尋ね、広告は出さない', () async {
      final platform = FakePlatform(
        canRequest: false,
        updateError: Exception('offline'),
      );
      final consent = AdConsent(platform);
      await consent.prepare();
      await consent.prompt();
      expect(platform.shown, ['ATT']);
      expect(consent.mode, isNull);
    });

    test('同意画面を出せなければ、ATT も次の起動に回す', () async {
      final notLoaded = FakePlatform(
        formRequired: true,
        canRequest: false,
        formError: Exception('load'),
      );
      final notShown = FakePlatform(
        formRequired: true,
        canRequest: false,
        showError: Exception('show'),
      );
      for (final platform in [notLoaded, notShown]) {
        final consent = AdConsent(platform);
        await consent.prepare();
        await consent.prompt();
        expect(platform.shown, isEmpty);
        expect(consent.mode, isNull);
      }
    });
  });

  group('尋ねるタイミング', () {
    Future<FakePlatform> start(
      WidgetTester tester, {
      FakePlatform? platform,
      double keyboard = 0,
    }) async {
      usePhoneScreen(tester);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final settings = AppSettings.load(prefs);
      addTearDown(settings.dispose);
      final fake = platform ?? FakePlatform();
      final consent = AdConsent(fake);
      addTearDown(consent.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: memoTheme(Brightness.light, AccentColor.vermilion),
          home: MemoPage(
            prefs: prefs,
            settings: settings,
            consent: consent,
            banner: ConsentPrompter(
              consent: consent,
              child: const SizedBox(width: 320, height: 50),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      return fake;
    }

    const long = Duration(seconds: 10);

    testWidgets('書いている間は出さず、キーボードを閉じてしばらくしてから出す', (tester) async {
      final platform = await start(tester, keyboard: 336);
      await tester.enterText(find.byType(TextField).first, 'メモ');
      await tester.pump(long);
      expect(platform.shown, isEmpty);

      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();
      await tester.pump(consentPromptDelay ~/ 2);
      expect(platform.shown, isEmpty);
      await tester.pump(consentPromptDelay);
      await tester.pump();
      expect(platform.shown, ['ATT']);
    });

    testWidgets('起動してすぐキーボードが開けば出さない', (tester) async {
      final platform = await start(tester);
      await tester.pump(const Duration(milliseconds: 500));
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pump();
      await tester.pump(long);
      expect(platform.shown, isEmpty);
    });

    testWidgets('外付けキーボードで打っている間は待つ', (tester) async {
      final platform = await start(tester);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      }
      expect(platform.shown, isEmpty);
      await tester.pump(long);
      await tester.pump();
      expect(platform.shown, ['ATT']);
    });

    testWidgets('設定を開いている間と、アプリを離れている間は出さない', (tester) async {
      final platform = await start(tester);
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      await tester.pump(long);
      expect(platform.shown, isEmpty);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      Navigator.of(tester.element(find.byType(SettingsSheet))).pop();
      await tester.pumpAndSettle();
      await tester.pump(long);
      expect(platform.shown, isEmpty);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(long);
      await tester.pump();
      expect(platform.shown, ['ATT']);
    });

    testWidgets('必要な地域でだけ、設定から同意を変えられる', (tester) async {
      const label = '広告のプライバシー設定';
      final platform = await start(
        tester,
        platform: FakePlatform(
          tracking: TrackingPermission.denied,
          privacyOptions: true,
        ),
      );
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(platform.shown, ['options']);
    });

    testWidgets('不要な地域では、設定に項目を出さない', (tester) async {
      await start(
        tester,
        platform: FakePlatform(tracking: TrackingPermission.denied),
      );
      await tester.tap(find.byTooltip('設定'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsSheet), findsOneWidget);
      expect(find.text('広告のプライバシー設定'), findsNothing);
    });
  });

  group('広告の設定', () {
    test('本番の ID は iOS のデバッグ以外でだけ使う', () {
      const testPublisher = 'ca-app-pub-3940256099942544/';
      expect(
        bannerUnitId(isIOS: true, debug: false),
        'ca-app-pub-8572237347685622/5322923796',
      );
      expect(bannerUnitId(isIOS: true), startsWith(testPublisher));
      for (final debug in [true, false]) {
        expect(
          bannerUnitId(isIOS: false, debug: debug),
          startsWith(testPublisher),
        );
      }
    });

    test('Info.plist に本番のアプリ ID と、許可を求める理由がある', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, contains('ca-app-pub-8572237347685622~7576397098'));
      expect(plist, contains('<key>NSUserTrackingUsageDescription</key>'));
      expect(plist, isNot(contains('3940256099942544')));
    });

    test('許可がないときは、パーソナライズしない広告を求める', () {
      expect(adRequestFor(AdMode.nonPersonalized).nonPersonalizedAds, isTrue);
      expect(adRequestFor(AdMode.personalized).nonPersonalizedAds, isNull);
    });
  });
}
