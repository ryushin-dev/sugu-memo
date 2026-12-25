# すぐメモ

開いたらすぐ書ける、ページをめくるメモ帳です(iOS / Android、Flutter 製)。

一覧画面はありません。紙のメモ帳と同じように、左右にめくって読み書きします。

## 使い方

| したいこと | 操作 |
| --- | --- |
| 書く | 開くだけ。最後に開いていたページの末尾から、すぐに書き始められます |
| ページをめくる | 左右にスワイプ(ページ位置の表示の左右をタップしても移動できます) |
| 新しいページを作る | 最後のページの先へスワイプ、または ＋ |
| コピー・共有 | ツールバーのボタン。表示中のページの全文が対象です |
| ページを削除する | ツールバーのボタン。5 秒間は「元に戻す」で、元の位置に復元できます |
| キーボードを閉じる | 紙の上を下へなぞる |

- 入力内容は端末内に自動保存されます。保存すると、文字数の横に小さなチェックが一瞬出ます。
- 空のまま離れたページは自動で片付きます。
- 文字数は改行を除いて数えます。
- ライト / ダークは端末の設定に合わせて切り替わります。
- v1(1 画面だけの版)のメモは、初回起動時に 1 ページ目へ引き継がれます。

## Web プレビュー

<https://ryushin-dev.github.io/sugu-memo/>

iPhone などのブラウザで画面と操作感を確認するためのものです。`main` への push で `.github/workflows/pages.yml` が動き、GitHub Pages に公開されます。

Web プレビューに実際の広告は表示されません。画面下部には、広告と同じ高さ(50px)のプレースホルダーだけを表示します。メモは開いたブラウザ内に保存され、アプリ版とは共有されません。また、次の点がアプリ版と異なります。

- キーボードは、紙に触れるまで開きません。
- 共有に対応していないブラウザでは、共有ボタンは全文のコピーで代えます。
- パソコンでは、トラックパッドの横スクロール(マウスは Shift + ホイール)、またはページ位置の表示の左右のクリックでめくります。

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

## 構成

| ファイル | 役割 |
| --- | --- |
| `lib/memo_book.dart` | ページの並び、保存・移行、削除と復元 |
| `lib/memo_page.dart` | 画面全体とページ送り |
| `lib/memo_card.dart` | 1 ページ分の紙(入力欄) |
| `lib/page_drag_layer.dart` | 入力欄の上でも確実にめくれるようにする層 |
| `lib/page_indicator.dart` / `lib/memo_toolbar.dart` | ページ位置の表示、ツールバー |
| `lib/theme.dart` | 配色と部品の見た目 |
| `lib/ad_banner*.dart` | バナー広告(Web はプレースホルダー) |

**新しいページの仕組み:** ページの並びの末尾には、常に空のページが 1 枚あります。書き始めると次の空ページが足され、空のページは保存されません。スワイプの行き過ぎを検知する方式と違い、「新しいページを作る」操作が普通のページ送りと同じになります。

## アイコンと起動画面

アイコンの原画は `tool/generate_icons.dart` にベクターで描いてあります。絵柄を変えたら次を実行すると、iOS・Android・Web の全サイズを書き出します。

```sh
flutter test tool/generate_icons.dart
```

起動画面は、紙の背景と同じ色です(ライト / ダーク)。色を変えるときは、`lib/theme.dart` の冒頭に挙げたファイルも合わせて直してください。

## 広告

`google_mobile_ads` のバナー(320x50)を使用しています。

**表示領域の方針:** 広告の読み込みに成功したときだけ高さを確保します。読み込み前・失敗時・非対応プラットフォーム(テスト環境を含む)では高さ 0 になり、その分だけ紙が広がります。バナーはツールバーの下に表示し、キーボード表示中はツールバーをキーボードのすぐ上に置くため、その上に移ります。横画面でキーボードを開いたときなど、高さが足りない間は書く場所を優先して隠します。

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
