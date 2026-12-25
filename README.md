# すぐメモ

起動したらすぐに書ける、1 画面だけのメモアプリです(iOS / Android、Flutter 製)。

- 起動と同時に入力欄へフォーカスし、キーボードが開きます。
- 入力内容は端末内に自動保存され、次回起動時に復元されます(カーソルは末尾)。
- 一覧・タイトル・フォルダはありません。
- 画面下部にバナー広告を表示します。

## Web プレビュー

<https://ryushin-dev.github.io/sugu-memo/>

iPhone などのブラウザで画面と操作感を確認するためのものです。`main` への push で `.github/workflows/pages.yml` が動き、GitHub Pages に公開されます。

Web プレビューに実際の広告は表示されません。画面下部には、広告と同じ高さ(50px)のプレースホルダーだけを表示します。メモは開いたブラウザ内に保存され、アプリ版とは共有されません。

## ビルド方法

Flutter stable(Dart 3.14.4 以上)が必要です。

```sh
flutter pub get
flutter analyze
flutter test
flutter run                      # 接続中の端末・エミュレータで実行
flutter build apk                # Android
flutter build ios --no-codesign  # iOS(macOS のみ・署名なし)
flutter build web --base-href /sugu-memo/  # Web プレビュー
```

## 広告

`google_mobile_ads` のバナー(320x50)を使用しています。

**表示領域の方針:** 広告の読み込みに成功したときだけ高さを確保します。読み込み前・失敗時・非対応プラットフォーム(テスト環境を含む)では高さ 0 になり、メモ欄が画面全体を使います。キーボード表示中は、バナーはキーボードのすぐ上に表示されます。

### TODO: テスト用 ID を本番 ID に差し替える

現在の ID はすべて Google 公式のテスト用です。リリース前に次の箇所を差し替えてください。

| 種類 | ファイル |
| --- | --- |
| iOS アプリ ID(`GADApplicationIdentifier`) | `ios/Runner/Info.plist` |
| Android アプリ ID(`APPLICATION_ID`) | `android/app/src/main/AndroidManifest.xml` |
| バナー広告ユニット ID(iOS / Android) | `lib/ad_banner_io.dart` |

本番広告の配信前に、同意取得(UMP / ATT)と iOS の `SKAdNetworkItems` の設定も必要に応じて行ってください。

## GitHub Actions による iOS ビルド

`main` への push で `.github/workflows/ios-build.yml` が動き、macOS 上で `flutter analyze` と `flutter build ios --no-codesign` を実行します。署名なしのビルド確認用のため、実機への配布や App Store への提出には別途署名設定が必要です。
