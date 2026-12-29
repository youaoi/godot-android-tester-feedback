# インストールマニュアル

[English](INSTALL.md) | 日本語

準備から、Firebase コンソールに最初のフィードバックが届くまでの手順です。上から順に進めてください。
メニューの名前は Godot 4.7 のものです。Firebase と Google Cloud のコンソールの表示は、変わることがあります。

1. [Godot で Gradle ビルドを使えるようにする](#1-godot-で-gradle-ビルドを使えるようにする)
2. [Firebase を準備する](#2-firebase-を準備する)
3. [アドオンを入れる](#3-アドオンを入れる)
4. [エクスポートプリセットを 2 つ作る](#4-エクスポートプリセットを-2-つ作る)
5. [ゲームに組み込む](#5-ゲームに組み込む)
6. [ビルドして端末で確かめる](#6-ビルドして端末で確かめる)
7. [最初のフィードバックを送る](#7-最初のフィードバックを送る)
8. [ストア用のビルドを毎回点検する](#8-ストア用のビルドを毎回点検する)

[コードを書くときの注意](#コードを書くときの注意) | [困ったとき](#困ったとき)

## 1. Godot で Gradle ビルドを使えるようにする

このアドオンは Android のライブラリを追加します。そのため、Godot に付属する完成済みの APK テンプレートでは使えません。

1. JDK 17 と Android SDK をインストールします。Godot 4.7 のビルドテンプレートは、platform 36 と build tools 36.1.0 を使います。
   詳しくは [Exporting for Android](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html) をご覧ください。
2. エディター設定の Export > Android で、Java SDK と Android SDK のパスを設定します。
3. 使っている Godot と同じ版のエクスポートテンプレートを入れます（Editor > Manage Export Templates）。
4. Project > Install Android Build Template を選びます。`res://android/build` が作られます。
   Godot を更新したら、入れ直してください。

最初のビルドでは、Gradle が Firebase SDK をダウンロードするので、インターネット接続が必要です。

## 2. Firebase を準備する

1. [Firebase コンソール](https://console.firebase.google.com/)で、プロジェクトを作るか、既存のものを開きます。
2. Android アプリを追加します。パッケージ名は、エクスポートプリセットの Package > Unique Name と、大文字・小文字まで同じにします。後から変更できません。
   プリセットの初期値 `com.example.$genname` はプロジェクト名によって変わるので、手順 4 でプリセットを作るときに固定の名前にしてください。
3. `google-services.json` をダウンロードし、**Godot のプロジェクトフォルダの外に保存します**。この後にコンソールが案内する Gradle の設定は、アドオンが行うので不要です。
4. App Distribution を開き、アプリを選んで「Get started（使ってみる）」を押します。
5. Google Cloud コンソールで同じプロジェクトを選び、
   [Firebase App Testers API](https://console.cloud.google.com/apis/library/firebaseapptesters.googleapis.com) を有効にします。

> **プロジェクトの外に置く理由:** Godot は `.json` をリソースとして扱います。「すべてのリソースをエクスポート」の設定では、
> プロジェクト内の `google-services.json` が、すべてのビルドに入ります。アドオンがオフでも、ストア用のビルドでも同じです。
> 中に置く必要があるときは、**すべての**プリセットの除外フィルターに `*google-services.json` を、`.gitignore` に `google-services.json` を加えてください。

## 3. アドオンを入れる

1. [Godot Asset Store](https://store.godotengine.org/asset/youaoi/tester-feedback-for-android/) か [GitHub のリリース](https://github.com/youaoi/godot-android-tester-feedback/releases/latest)からアドオンをダウンロードし、自分のプロジェクトに `addons/android_tester_feedback` フォルダができるように展開します。`bin` フォルダには Android のライブラリが入っているので、必ず残してください。
2. Project > Project Settings > Plugins で「Tester Feedback for Android」を有効にします。エクスポートの設定項目は、有効にした後に現れます。
3. プロジェクト設定の `input_devices/pointing/emulate_mouse_from_touch` はオンのままにします（初期値はオン）。描き込み画面で使います。

## 4. エクスポートプリセットを 2 つ作る

テスター用の設定がストア用のビルドに混ざらないように、Android のプリセットを分けます。

| 項目 | テスター用 | ストア用 |
| --- | --- | --- |
| Use Gradle Build | オン | 任意 |
| Export Format | APK | 通常は AAB |
| Package > Unique Name | Firebase に登録した名前 | ストアで使う名前 |
| `android_tester_feedback/enabled` | **オン** | **オフ** |
| `android_tester_feedback/google_services_json` | `google-services.json` を選ぶ | 空 |

- テスター用のビルドには、毎回同じ鍵で署名します。デバッグビルドならデバッグ用の鍵、リリースビルドならプリセットに設定した自分の鍵です。署名が違うと、Android は上書きインストールを受け付けません。
- 配信のたびに version code を上げます。どのビルドへのフィードバックかを見分けられます。
- スクリプトや CI では、環境変数 `ANDROID_TESTER_FEEDBACK=1` と
  `ANDROID_TESTER_FEEDBACK_GOOGLE_SERVICES_JSON=/path/to/google-services.json` を使えます。プリセットより優先されるので、ストア用のビルドでは設定されていないことを確かめてください。
- 別の Firebase プラグインなどが、すでに Firebase の文字列リソースをビルドに入れている場合は、ファイルの欄を空にします。同じ値が重なると、Gradle ビルドが失敗することがあります。

## 5. ゲームに組み込む

1. メインシーンなど、ゲーム中ずっと読み込まれているシーンに `AndroidTesterFeedback` ノードを追加します。
2. テスター用のボタンを用意し、Android の戻るボタンで描き込み画面を閉じられるようにします。

```gdscript
@onready var feedback: AndroidTesterFeedback = $AndroidTesterFeedback
@onready var feedback_button: Button = $FeedbackButton


func _ready() -> void:
	feedback_button.visible = feedback.is_available()  # ストア用のビルドやパソコンでは隠れます
	feedback_button.pressed.connect(feedback.open)
	feedback.failed.connect(func(reason: String) -> void: print("Feedback failed: ", reason))
	print("Feedback: ", feedback.status())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and feedback.is_open():
		feedback.cancel()
```

Godot の初期設定では、戻るボタンでゲームが終了します。`cancel()` を使うには、プロジェクト設定の
`application/config/quit_on_go_back` をオフにし、ほかの画面での戻るボタンの動作も自分で用意してください。

3. 文言は英語が初期値です。日本語にするときは `text_title`、`text_undo`、`text_clear`、`text_cancel`、`text_next`、`form_notice` を書き換え、日本語を表示できるフォントを `theme` に設定します。

ボタンは必ず用意してください。スクリーンショットを検知できるのは、Android 14 以降で、端末のボタンを使って撮ったときだけです。

## 6. ビルドして端末で確かめる

1. テスター用のプリセットでエクスポートし、**ログを確認します**。アドオンからはエクスポートを止められないので、問題があってもビルドは完了します。
   `Tester Feedback for Android:` で始まる行を探してください。
2. APK をインストールし、`status()` の出力を見ます。

| `status()` | 意味 |
| --- | --- |
| `ready` | ライブラリと Firebase の値が入っています。 |
| `plugin_missing` | ライブラリが入っていません。[困ったとき](#困ったとき)をご覧ください。 |
| `firebase_not_configured` | ライブラリは入っていますが、Firebase の値がありません。 |
| `unsupported_platform` | Android ではありません。 |

3. 端末のボタンでスクリーンショットを撮るか、用意したボタンを押します。描き込み画面が開きます。

`ready` は、手順 2-5 の API やテスターのアカウントまで確かめた結果ではありません。それらは、実際に送信して確かめます。

## 7. 最初のフィードバックを送る

Firebase が受け付けるのは、App Distribution に登録されたビルドについて、招待されたテスターが送ったものだけです。

1. App Distribution に同じ APK をアップロードし、自分をテスターに加えて配信します。
2. 端末で招待を承諾し、**App Distribution から**ゲームをインストールします。パソコンから入れたものは使いません。
3. スクリーンショットを撮って描き込み、「Next」を押します。招待を承諾したアカウントでログインし、コメントを書いて送ります。
4. そのリリースの「Tester feedback」にフィードバックが表示されます。

配信せずにフォームの表示だけを見たいときは、Firebase の開発者モードを使います。このモードでは**送信されません**。

```sh
adb shell setprop debug.firebase.appdistro.devmode true   # 元に戻すときは false
```

## 8. ストア用のビルドを毎回点検する

Firebase SDK には、Google Play が認めていない自己更新のコードが含まれています。次の 2 つのコマンドが、`unzip` のエラーなしに、どちらも `0` と表示することを確かめてください
（macOS と Linux。APK にも AAB にも使えます）。

```sh
unzip -p game.aab '*.dex' | grep -ac 'com/google/firebase/appdistribution'
unzip -l game.aab | grep -c 'google-services.json'
```

エクスポートが途中で止まると、`android/build/res/values/android_tester_feedback.xml` が残ることがあります。プラグインが有効なら、次の Android エクスポートで削除されます。
プラグインを無効にする、または取り除くときは、自分で削除してください。

## コードを書くときの注意

- **Android のライブラリの有無を `has_method()` で調べないでください。** Godot 4.7 では、Java プラグインのメソッドに対して常に `false` を返すので、
  正しく入っていても「ない」と判断してしまいます。ノードの `status()` か `is_available()` を使います。ほかの Java プラグインを直接呼ぶときは `has_java_method()` を使います。
- **Java プラグインに `class_name` と同じ名前を付けないでください。** Android ではシングルトンがスクリプトのクラスを隠し、`.new()` が失敗します。
  パソコンでは再現せず、リリースビルドではエラーも表示されません。このアドオンのクラスは `AndroidTesterFeedback`、シングルトンは `AndroidTesterFeedbackLibrary` です。どちらの名前も、自分のクラスやプラグインには使わないでください。
- **`closed(true)` は「送信完了」ではありません。** 画像を Firebase のフォームに渡したという意味です。テスターがフォームで送信をやめることもあります。
- **テスターが撮ったスクリーンショットは、アプリに渡されません。** アドオンがゲームの画面を撮り直すので、システムのダイアログやほかのアプリは写りません。
  自分のメニューを写したくないときは、隠してから `open()` を呼びます。

## 困ったとき

| 症状 | 確かめること |
| --- | --- |
| エクスポートの設定項目がない | プラグインを有効にしたか（手順 3）。 |
| 「Android build template not installed」や「install the Android build template first」と出る | 手順 1-4。 |
| ログに「no Android client for package ...」と出る | プリセットと Firebase のアプリでパッケージ名が違うか、ファイルのパスが間違っています。 |
| `plugin_missing` になる | 書き出したプリセットで `enabled` と Use Gradle Build がオンか。環境変数 `ANDROID_TESTER_FEEDBACK` が `1` 以外になっていないか。 |
| `firebase_not_configured` になる | ファイルを選んだか。エクスポートのログにエラーがないか。 |
| Gradle がリソースの重複を報告する | 別のプラグインが Firebase の値を入れています。ファイルの欄を空にします。 |
| スクリーンショットを撮っても何も起きない | Android 13 以前、端末のボタン以外での撮影、`detect_screenshots` がオフのいずれか。ゲーム内のボタンを使います。 |
| 描き込めない | `emulate_mouse_from_touch` がオフになっています。 |
| 文字が四角になる | フォントにその文字がありません。`theme` を設定します。 |
| ログインや送信に失敗する | 同じプロジェクトで App Testers API を有効にしたか。App Distribution からインストールしたビルドか。招待を承諾したアカウントか。開発者モードがオフか。 |
| 通知が出ない | 通知の許可が断られています。2 回断られた後は、テスターが端末の設定で許可する必要があります。 |
| エミュレーターで画面が止まる | Compatibility レンダラーを試します。 |
| エミュレーターでスクリーンショットが検知されない | `adb shell input keycombination -t 600 26 25` を使います（Android 14 以降）。 |

詳しく調べるときは、端末のログを絞り込みます: `adb logcat -s godot AndroidTesterFeedback`
`google-services.json` や、テスターの情報を含むログを、公開の場所に貼らないでください。
