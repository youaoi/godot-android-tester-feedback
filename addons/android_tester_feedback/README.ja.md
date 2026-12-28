# Tester Feedback for Android

[English](README.md) | 日本語

Android のテスターがスクリーンショットに描き込み、
[Firebase App Distribution](https://firebase.google.com/docs/app-distribution/collect-feedback-from-testers) を通して開発者に送れるようにします。

非公式のアドオンです。Google や Godot Foundation が作成・推奨するものではありません。

**状態: 0.1.0。** 実機では、Pixel 10（Android 17）1 台で、送信できることを確認しました。使用している Firebase SDK はベータ版です。

## 使うときの流れ

1. テスターがスクリーンショットを撮るか、ゲーム内のボタンを押します。
2. 描き込み画面が開きます。テスターは問題の箇所を丸で囲み、「Next」を押します。
3. Firebase のフォームが開きます。テスターはコメントを書いて送信します。必要なときは、Google アカウントでのログインを求められます。
4. Firebase コンソールの App Distribution に、フィードバックが届きます。

## 必要なもの

- Godot 4.7 と Android ビルドテンプレート（Gradle ビルド）。
- App Distribution を使う Firebase プロジェクト。Firebase App Testers API も有効にしてください。
- App Distribution からビルドをインストールするテスター。
- プロジェクト設定の「Emulate Mouse From Touch」がオンであること（初期値はオン）。描き込み画面で使います。
- スクリーンショットの自動検知には Android 14 以降が必要です。検知できるのは、端末のボタンで撮ったときだけです。それ以外の端末では、ボタンから `open()` を呼んでください。

## 設定

ここでは要点だけを説明します。Firebase の準備から最初のフィードバックが届くまでの全手順と、困ったときの対処は、[インストールマニュアル](INSTALL.ja.md)をご覧ください。

1. `addons/android_tester_feedback` をプロジェクトにコピーし、プラグインを有効にします。
2. テスター用の Android エクスポートプリセットで `android_tester_feedback/enabled` をオンにし、`google-services.json` を選びます。このファイルは、プロジェクトフォルダの外に置いてください。中に置くと、Godot がすべてのビルドに入れてしまいます。公開リポジトリにもコミットしないでください。
3. ゲーム中ずっと読み込まれているシーンに、`AndroidTesterFeedback` ノードを追加します。
4. スクリーンショットを検知できない端末のために、ボタンを用意します。

```gdscript
if feedback.is_available():
    feedback_button.show()
    feedback_button.pressed.connect(feedback.open)
```

`show_notification` をオンにすると、Firebase のフィードバック用の通知も表示します。Android 13 以降では、ゲームの起動時に通知の許可を求めます。
2 回断られると、Android は再び確認しません。その場合は、テスターが端末の設定で通知をオンにする必要があります。結果は `notification_result` で分かります。

スクリプトや CI では、次の環境変数がプリセットより優先されます。

| 環境変数 | 値 |
| --- | --- |
| `ANDROID_TESTER_FEEDBACK` | `1` でオン。それ以外の値は、空でもオフになります。 |
| `ANDROID_TESTER_FEEDBACK_GOOGLE_SERVICES_JSON` | `google-services.json` のパス。 |

**ストア用のビルドでは、必ずオフにしてください。** SDK には、Google Play が認めていない自己更新のコードが含まれています。
オフのときは、ライブラリも、権限も、Firebase の設定値もビルドに入りません。
ストア用のビルドを点検する方法は、[マニュアル](INSTALL.ja.md#8-ストア用のビルドを毎回点検する)にあります。

- SDK が求めるインストールとストレージの権限は、アドオンが取り除きます。エクスポートプリセットでゲーム自身が求めている権限は残します。
- `google-services.json` の値は、エクスポート中だけ `android/build` に書き込み、終わると削除します。
- 設定に問題があっても、アドオンからエクスポートを止めることはできません。ログにエラーがないかを確かめ、ビルドしたゲームで `status()` を確認してください。
- Firebase の文字列リソースがすでにプロジェクトにある場合は、ファイルの欄を空にしておきます。

## API

| メンバー | 用途 |
| --- | --- |
| `is_available()` | このビルドでフィードバックを送れるかどうか。 |
| `open()` | ゲームの画面を撮り、描き込み画面を開きます。 |
| `open_with_image(image)` | 用意した画像で描き込み画面を開きます。 |
| `cancel()` | 描き込み画面を閉じます。Android の戻るボタンで呼んでください。 |
| `status()` | `ready`（使用可）、`unsupported_platform`（Android 以外）、`plugin_missing`（ライブラリなし）、`firebase_not_configured`（Firebase が未設定）のいずれか。 |
| `can_detect_screenshots()` | この端末でスクリーンショットを検知できるかどうか。 |
| `opened`、`closed(submitted)`、`failed(reason)`、`notification_result(result)` | シグナル。 |

`closed` の `submitted` が `true` になるのは、画像を Firebase のフォームに渡したときです。送信が完了したことを示すものではありません。

主なプロパティは `detect_screenshots`、`show_notification`、`form_notice`、`pause_while_open` です。
画面の文言、色、テーマ、コメント欄の上に出す説明も、ノードのプロパティで変えられます。
画面の文言の初期値は英語です。日本語にするときは、`text_title`、`text_undo`、`text_clear`、`text_cancel`、`text_next`、`form_notice` を書き換え、日本語を表示できるフォントを `theme` に設定してください。

Android は、撮影されたスクリーンショットをアプリに渡しません。そのため、アドオンがゲームの画面を撮り直します。

## プライバシー

フィードバックには、画像、コメント、テスターのアカウントが含まれます。そのことを `form_notice` でテスターに伝えてください。
最後の画像は、次のフィードバックを送るか、次にゲームを起動するまで、アプリ専用の保存領域に残ります。

Firebase は、テスターの名前、メールアドレス、端末とインストールの ID、フィードバックの内容を、削除を依頼するまで保存します。
詳しくは [Firebase のプライバシーとセキュリティ](https://firebase.google.com/support/privacy)をご覧ください。
テスターにもそのことを伝え、テスターの画像やコメントは GitHub の Issue などの公開の場に載せないでください。

## ライセンス

MIT ライセンスです。`LICENSE.md` をご覧ください。Firebase SDK は Gradle がダウンロードするもので、別のライセンスが適用されます。
Android と Firebase は Google LLC の商標です。
