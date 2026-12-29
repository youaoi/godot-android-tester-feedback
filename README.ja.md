<img src="icon.svg" width="96" alt="">

# Tester Feedback for Android

[English](README.md) | 日本語

[![Test](https://github.com/youaoi/godot-android-tester-feedback/actions/workflows/test.yml/badge.svg)](https://github.com/youaoi/godot-android-tester-feedback/actions/workflows/test.yml)
[![Release](https://img.shields.io/github/v/release/youaoi/godot-android-tester-feedback)](https://github.com/youaoi/godot-android-tester-feedback/releases/latest)
![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478cbf)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE.md)

Godot 4.7 用のアドオンです。Android のテスターがスクリーンショットに描き込み、Firebase App Distribution を通して開発者に送れます。
ゲームへの組み込み方は[インストールマニュアル](addons/android_tester_feedback/INSTALL.ja.md)、機能と API は[アドオンの README](addons/android_tester_feedback/README.ja.md) をご覧ください。

## 入手する

- [Godot Asset Store](https://store.godotengine.org/asset/youaoi/tester-feedback-for-android/)
- [GitHub のリリース](https://github.com/youaoi/godot-android-tester-feedback/releases/latest): `tester-feedback-for-android-*.zip` と SHA-256

どちらも中身は `addons/android_tester_feedback` フォルダです。自分のプロジェクトのフォルダに展開してください。

## このリポジトリの内容

| パス | 内容 |
| --- | --- |
| `addons/android_tester_feedback` | アドオン本体。ゲームに必要なのはこのフォルダだけです。 |
| `android_plugin` | アドオンの `bin` フォルダに入っている Android ライブラリの Java ソース。 |
| [`docs/tester-guide`](docs/tester-guide/README.ja.md) | フィードバックの送り方をテスターに伝える画像のテンプレート。 |
| `demo` | デモのシーン。パソコンでも開けますが、フィードバックは送れません。 |
| `tests` | 端末がなくても実行できるテスト。 |

## テスターに使い方を伝える

[テスター向け案内のテンプレート](docs/tester-guide/README.ja.md)で、自分のゲームのスクリーンショットを入れた 1 枚の画像を作れます。
英語版と日本語版があり、AI に作ってもらうためのプロンプトも付いています。

## Android でデモを試す

1. Firebase プロジェクトに、パッケージ名 `com.example.testerfeedback` の Android アプリを登録します。
   `google-services.json` をこのフォルダに保存してください。このファイルは Git の管理対象から外してあります。
2. Godot で「プロジェクト > Android ビルドテンプレートのインストール」を選びます。
3. プリセット「Android testers」でエクスポートします。
4. APK を Firebase App Distribution にアップロードし、テスターとしてインストールします。

描き込み画面は、4 を行わなくても試せます。送信には 4 が必要です。Firebase に登録されたリリースでないと送れません。

## 開発

```sh
GODOT=/path/to/godot scripts/test.sh
JAVA_HOME=/path/to/jdk17 ANDROID_HOME=/path/to/sdk scripts/build_library.sh   # android_plugin を変更したとき
```

[変更履歴](CHANGELOG.md) · [協力の方法](CONTRIBUTING.md) · [セキュリティ](SECURITY.md) ·
[フィードバックに含まれる情報](addons/android_tester_feedback/README.ja.md#プライバシー)（前の 3 つは英語です）

MIT ライセンスです。非公式のアドオンであり、Google や Godot Foundation が作成・推奨するものではありません。
Android と Firebase は Google LLC の商標です。
