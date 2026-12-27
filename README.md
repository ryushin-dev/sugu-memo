# さらメモ

開いたらすぐ書ける、ページをめくるメモ帳です(iOS / Android、Flutter 製)。

一覧画面はありません。紙のメモ帳と同じように、左右にめくって読み書きします。

## 使い方

| したいこと | 操作 |
| --- | --- |
| 書く | 開くだけ。最後に開いていたページの末尾から、すぐに書き始められます |
| ページをめくる | 左右にスワイプ(ツールバー中央の、ページ位置の表示の左右をタップしても移動できます) |
| 新しいページを作る | 最後のページの先へスワイプ、または ＋ |
| 今の位置を知る | めくったりスクロールしたりする間だけ、ツールバーの「1 / 3」の下に細い帯が出ます。長いメモでは、読み進めた分も帯に表れます |
| 探す | ツールバーの虫めがね。全ページから探し、結果に触れるとそのページへ移ります |
| コピー | ツールバーのボタン。表示中のページの全文が対象です |
| ページを削除する | ツールバーのボタン、またはツールバーを上へスワイプ(ボタンの上からでもできます)。スワイプのときは確認が出ます。どちらも 5 秒間は「元に戻す」で、元の位置に復元できます。空白のページも同じように削除でき、1 つ前のページ(なければ次のページ)が開きます |
| 色や外観を変える | ツールバーの歯車。テーマカラー(朱色・アンバー・ブルー・グリーン・ピンク・パープル・グレー)と、外観(システム・ライト・ダーク)を選べます。選ぶとすぐに変わり、次に開いたときも残ります |
| キーボードを閉じる | キーボードを開いている間だけツールバーに出るボタン、または本文を下へなぞる |

- 入力内容は端末内に自動保存されます。保存すると、文字数の横に小さなチェックが一瞬出ます。
- 空のまま離れたページは自動で片付きます。
- 文字数は改行を除いて数えます。
- ライト / ダークは端末の設定に合わせて切り替わります。設定で、どちらかに固定することもできます。
- v1(1 画面だけの版)のメモは、初回起動時に 1 ページ目へ引き継がれます。

## 検索

打つそばから、全ページの結果がページ順に並びます。一致した箇所には印がつき、結果に触れるとそのページの一致した箇所まで移って、数秒だけ印を出します。

- ことばの一部だけでも見つかります。
- 大文字と小文字、全角と半角、ひらがなとカタカナは区別しません(「ぎゅうにゅう」で「ギュウニュウ」も見つかります)。漢字の読みでは探せません。
- 空白で区切ると、すべてのことばを含むページに絞り込みます。
- 結果から開いた直後にもう一度検索を開くと、前の検索語が残っています。

## ブランチの流れ

ふだんの開発は `develop` で行い、配布するときに `main` へマージします。**`main` へのマージ = TestFlight への配布**です。

```text
develop(開発・確認) ──マージ──> main(TestFlight へ配布)
```

| ワークフロー | `develop` に push | `main` に push | 手動実行 |
| --- | --- | --- | --- |
| Web プレビュー(`pages.yml`、無効化済み) | − | − | − |
| 紹介ページ(`docs/`、GitHub Pages) | − | ○ | − |
| iOS ビルド確認(`ios-build.yml`) | ○ | ○ | − |
| TestFlight(`testflight.yml`) | **動かない** | ○ | ○ |

- Web プレビューの公開はやめました。`pages.yml` は GitHub 側で無効にしてあります。有効に戻すと紹介ページを上書きするため、そのままにしてください。
- `main` にマージする前に、下の「TestFlight 手順」の準備を済ませてください。Secrets が未登録だと、TestFlight のワークフローは失敗します。

## 紹介ページとプライバシーポリシー

- 紹介: <https://ryushin-dev.github.io/sugu-memo/>
- プライバシーポリシー: <https://ryushin-dev.github.io/sugu-memo/privacy.html>

`docs/` の静的な HTML を、GitHub Pages が `main` ブランチからそのまま公開します。広告 SDK、同意画面、トラッキングの許可(ATT)、解析など、情報の扱いが変わる変更をしたときは、`docs/privacy.html` も合わせて直してください。

## Web 版での確認

手元で `flutter run -d chrome` を使うと、ブラウザで画面と操作感を確認できます。実際の広告は表示されず、同じ高さ(50px)のプレースホルダーだけが出ます。また、次の点がアプリ版と異なります。

- キーボードは、紙に触れるまで開きません。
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
flutter build web                # Web(確認用)
```

## 構成

| ファイル | 役割 |
| --- | --- |
| `lib/memo_book.dart` | ページの並び、保存・移行、削除と復元 |
| `lib/memo_page.dart` | 画面全体とページ送り |
| `lib/memo_card.dart` | 1 ページ分の本文(入力欄) |
| `lib/memo_search.dart` | 検索の照合と、結果に出す抜粋 |
| `lib/search_page.dart` | 検索画面 |
| `lib/match_flash.dart` | 検索で開いた箇所につける印 |
| `lib/page_drag_layer.dart` | 入力欄の上でも確実にめくれるようにする層 |
| `lib/memo_panel.dart` | 本文の上に浮かべるピル型のパネル(下の 2 つを 1 段に収める) |
| `lib/page_indicator.dart` / `lib/memo_toolbar.dart` | ページ位置の表示、ツールバー |
| `lib/line_icon.dart` | 細い線のアイコン |
| `lib/position_bar.dart` | 動いている間だけ出る、現在位置の帯 |
| `lib/swipe_delete.dart` | ツールバーを上へスワイプして削除する操作と、その確認 |
| `lib/app_settings.dart` / `lib/settings_sheet.dart` | 見た目の設定(色の候補と保存)、設定のシート |
| `lib/theme.dart` | 配色と部品の見た目 |
| `lib/ad_banner*.dart` | バナー広告(Web はプレースホルダー) |
| `lib/ad_consent*.dart` | 広告の同意(UMP・ATT)の流れと、確認を出すタイミング |

**新しいページの仕組み:** ページの並びの末尾には、常に空のページが 1 枚あります。書き始めると次の空ページが足され、空のページは保存されません。スワイプの行き過ぎを検知する方式と違い、「新しいページを作る」操作が普通のページ送りと同じになります。末尾の空のページを削除したときは、1 つ前のページを開き、末尾には新しい空のページを補います。空のページ 1 枚だけのときは削除できません。

## 書体

書体は指定せず、端末のシステムフォントで表示します。iOS では純正メモと同じ San Francisco とヒラギノ角ゴシックになります。フォントは同梱していません。Web 版は iPhone で開いても端末のフォントを使えないため、Roboto と Noto Sans で代わりに表示されます。

## アイコンと起動画面

アイコンの原画は `tool/generate_icons.dart` にベクターで描いてあります。絵柄を変えたら次を実行すると、iOS・Android・Web の全サイズを書き出します。

```sh
flutter test tool/generate_icons.dart
```

起動画面は、紙の背景と同じ色です(ライト / ダーク)。色を変えるときは、`lib/theme.dart` の冒頭に挙げたファイルも合わせて直してください。

## 広告

`google_mobile_ads` のバナー(320x50)を使用しています。

**表示領域の方針:** 広告の読み込みに成功したときだけ高さを確保します。読み込み前・失敗時・非対応プラットフォーム(テスト環境を含む)では高さ 0 になり、その分だけ本文が広がります。バナーはツールバーの下(画面の下端)に表示します。キーボードを開いている間は、書く場所の確保と誤タップ防止のために隠し、触れても反応しないようにします。読み込んだ広告は破棄せず、キーボードを閉じると同じものを表示します。画面の高さが足りないときも隠します。

### 広告 ID

| 種類 | ファイル | 現在の値 |
| --- | --- | --- |
| iOS アプリ ID(`GADApplicationIdentifier`) | `ios/Runner/Info.plist` | 本番 |
| iOS バナー広告ユニット ID | `lib/ad_banner_io.dart` | 本番(デバッグビルドではテスト用) |
| Android アプリ ID(`APPLICATION_ID`) | `android/app/src/main/AndroidManifest.xml` | **テスト用** |
| Android バナー広告ユニット ID | `lib/ad_banner_io.dart` | **テスト用** |

**Android は AdMob に未登録のため、すべてのビルドでテスト用 ID のままです。** Android 版を公開する前に、登録して差し替えてください(今回の審査は iOS のみ)。

TestFlight 版はリリースビルドなので、本番の広告が出ます。自分の広告には触れないでください。確認に使う端末は、AdMob の「テストデバイス」に登録しておくと安全です。

### 同意の流れ(UMP → ATT)

流れは `lib/ad_consent.dart`、SDK の呼び出しは `lib/ad_consent_io.dart` にあります。

1. 最初の画面を描いた後、裏で UMP の同意情報を更新します。起動も入力も待たせません。
2. 尋ねることがあれば、キーボードを閉じて約 1.5 秒たってから出します。検索や設定を開いている間、外付けキーボードで打っている間は出しません。
3. 同意が必要な地域(EEA など)では UMP の同意画面を出し、続けて iOS の ATT を求めます。それ以外の地域では ATT だけです。
4. 広告をリクエストしてよい(`canRequestAds`)と決まってから、広告 SDK を初期化してバナーを読み込みます。

| 状態 | 広告 |
| --- | --- |
| ATT を許可 | 通常の広告(UMP の選択は SDK が反映) |
| ATT を拒否・制限 | パーソナライズしない広告(`nonPersonalizedAds`) |
| 同意の情報を一度も得られない(初回から圏外、AdMob の設定もれなど) | 出さない。次の起動でやり直す |

2 回目以降は、前回の答えを使ってすぐに読み込みます。同意が必要な地域では、設定に「広告のプライバシー設定」が出て、あとから変えられます。

**AdMob 側の準備:** AdMob の「プライバシーとメッセージ」で、iOS アプリ向けの欧州の規制(GDPR)のメッセージを作成・公開してください。公開していないと UMP の更新が失敗し、広告が表示されない可能性があります。

`SKAdNetworkItems` は未設定です。広告の効果測定のために Google が推奨しているもので、なくても広告は表示されます。

## GitHub Actions による iOS ビルド

`develop` か `main` への push で `.github/workflows/ios-build.yml` が動き、macOS 上で `flutter analyze` と `flutter build ios --no-codesign` を実行します。署名なしのビルド確認用です。TestFlight への配布は、次の「TestFlight 手順」で行います。

## TestFlight 手順

`.github/workflows/testflight.yml` は、`main` への push(`develop` からのマージ)で動き、解析・テスト・ビルド・署名・TestFlight へのアップロードまでをまとめて行います。手動でも実行できます。`develop` への push では動きません。

### 1. Apple 側の準備(初回のみ)

1. Apple Developer Program に登録し、[Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list) で App ID `com.ryushin.suguMemo`(Explicit)を登録する。
2. [App Store Connect](https://appstoreconnect.apple.com/) の「アプリ」で、このバンドル ID を使う iOS アプリを新規作成する。
3. App Store Connect の「ユーザとアクセス」→「統合」→「App Store Connect API」で、**チームキー**を **Admin** ロールで作成し、`.p8` ファイルをダウンロードする(ダウンロードできるのは 1 回だけ)。Admin にするのは、クラウド管理の配布証明書で自動署名するためです。

未同意の契約があると署名やアップロードに失敗します。App Store Connect に案内が出ていれば、先に同意してください。

### 2. Secrets の登録(初回のみ)

GitHub の Settings → Secrets and variables → Actions に、次の 4 つを登録します。1 つでも欠けていると、最初のステップで不足分を表示して止まります。

| Secret 名 | 内容 |
| --- | --- |
| `APP_STORE_CONNECT_API_KEY_ID` | API キーのキー ID |
| `APP_STORE_CONNECT_API_ISSUER_ID` | API キー画面に表示される Issuer ID |
| `APP_STORE_CONNECT_API_KEY_BASE64` | `.p8` ファイル全体を Base64 にした文字列 |
| `APPLE_TEAM_ID` | Apple Developer の Membership details にあるチーム ID |

Base64 の文字列は、次のコマンドでクリップボードに入ります。

```sh
base64 -i AuthKey_XXXXXXXXXX.p8 | pbcopy   # macOS
```

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\AuthKey_XXXXXXXXXX.p8")) | Set-Clipboard   # Windows
```

`.p8` ファイルや値は、リポジトリにコミットしないでください。チーム ID もプロジェクトには書かず、ビルド時に `DEVELOPMENT_TEAM` と書き出し設定の `teamID` として渡します。

### 3. 実行

`develop` を `main` にマージすると自動で動きます。手動で動かすときは、GitHub の Actions → **TestFlight** → **Run workflow** で `main` を選んで実行します。ビルド番号は通常、空欄のままで構いません。

### ビルド番号の決まり

- 空欄なら、このワークフローの実行番号(`github.run_number`)を使います。実行のたびに 1 ずつ増えます。
- `pubspec.yaml` の `version` のうち、使うのは `+` より前(例: `2.1.0`)だけです。`+` 以降のビルド番号は `--build-number` で上書きされます。
- 同じバージョンでは、アップロード済みの番号より大きくする必要があります。大きい番号を手入力した場合、実行番号がそれを超えるまでは以後も手入力するか、`pubspec.yaml` のバージョンを上げてください。
- 「Re-run jobs」では実行番号が変わりません。アップロード後にやり直すときは、Run workflow で新しく実行してください。

### テスターへの配布

- アップロード後、Apple 側の処理が終わると App Store Connect の「TestFlight」にビルドが表示されます。
- 「輸出コンプライアンス」の質問が出たら回答してください。回答するまで配布できません。
- 内部テスターは、App Store Connect のユーザーとして追加した人(最大 100 人)です。内部テスト用のグループを作ってテスターを追加すれば、ベータ版の審査なしで配布できます。
- 外部テスターへの配布には、ベータ版の審査が必要です。
