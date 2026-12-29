<img src="icon.svg" width="96" alt="">

# Tester Feedback for Android

English | [日本語](README.ja.md)

[![Test](https://github.com/youaoi/godot-android-tester-feedback/actions/workflows/test.yml/badge.svg)](https://github.com/youaoi/godot-android-tester-feedback/actions/workflows/test.yml)
[![Release](https://img.shields.io/github/v/release/youaoi/godot-android-tester-feedback)](https://github.com/youaoi/godot-android-tester-feedback/releases/latest)
![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478cbf)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE.md)

A Godot 4.7 add-on: Android testers take a screenshot, draw on it and send it to you through Firebase App Distribution.
How to put it in your game: [the installation manual](addons/android_tester_feedback/INSTALL.md).
What it does and its API: [the add-on's README](addons/android_tester_feedback/README.md).

## Get it

- [Godot Asset Store](https://store.godotengine.org/asset/youaoi/tester-feedback-for-android/)
- [GitHub releases](https://github.com/youaoi/godot-android-tester-feedback/releases/latest): the `tester-feedback-for-android-*.zip` file and its SHA-256

Both hold the folder `addons/android_tester_feedback`. Extract it into your project's folder.

## This project

| Path | Contents |
| --- | --- |
| `addons/android_tester_feedback` | The add-on. This folder is all a game needs. |
| `android_plugin` | Java source of the Android library in the add-on's `bin` folder. |
| [`docs/tester-guide`](docs/tester-guide/README.md) | A picture template that shows testers how to send feedback. |
| `demo` | A demo scene. On a computer it opens, but it cannot send feedback. |
| `tests` | Checks that need no device. |

## Tell your testers how to use it

The [tester guide template](docs/tester-guide/README.md) makes a one-page picture with a screenshot of your game.
It comes in English and Japanese, with a prompt for AI coding agents.

## Try the demo on Android

1. Register an Android app with the package name `com.example.testerfeedback` in your Firebase project,
   and save its `google-services.json` in this folder. Git ignores the file.
2. In Godot, choose Project > Install Android Build Template.
3. Export with the preset "Android testers".
4. Upload the APK to Firebase App Distribution and install it as a tester.

The drawing screen also works without step 4. Sending does not: Firebase has to know the release.

## Develop

```sh
GODOT=/path/to/godot scripts/test.sh
JAVA_HOME=/path/to/jdk17 ANDROID_HOME=/path/to/sdk scripts/build_library.sh   # after a change in android_plugin
```

[Changes](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) ·
[What a report contains](addons/android_tester_feedback/README.md#privacy)

MIT license. This is an unofficial add-on, not made or endorsed by Google or the Godot Foundation.
Android and Firebase are trademarks of Google LLC.
