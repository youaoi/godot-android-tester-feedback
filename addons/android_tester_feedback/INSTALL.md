# Installation manual

English | [日本語](INSTALL.ja.md)

From an empty setup to the first report in the Firebase console. Follow the steps in order.
The menu names are those of Godot 4.7. The names in the Firebase and Google Cloud consoles can change.

1. [Prepare Godot for Gradle builds](#1-prepare-godot-for-gradle-builds)
2. [Prepare Firebase](#2-prepare-firebase)
3. [Install the add-on](#3-install-the-add-on)
4. [Make two export presets](#4-make-two-export-presets)
5. [Add it to your game](#5-add-it-to-your-game)
6. [Build and check on a device](#6-build-and-check-on-a-device)
7. [Send the first report](#7-send-the-first-report)
8. [Check every store build](#8-check-every-store-build)

[Pitfalls in code](#pitfalls-in-code) | [Troubleshooting](#troubleshooting)

## 1. Prepare Godot for Gradle builds

The add-on brings an Android library, so the ready-made APK template is not enough.

1. Install JDK 17 and the Android SDK. Godot 4.7's build template uses platform 36 and build tools 36.1.0.
   See [Exporting for Android](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html).
2. In Editor Settings, under Export > Android, set the Java SDK path and the Android SDK path.
3. Install the export templates of your Godot version (Editor > Manage Export Templates).
4. Choose Project > Install Android Build Template. This makes `res://android/build`.
   Install it again after you update Godot.

The first build needs an internet connection: Gradle downloads the Firebase SDK.

## 2. Prepare Firebase

1. In the [Firebase console](https://console.firebase.google.com/), create a project or open yours.
2. Add an Android app. Its package name must be exactly the same as Package > Unique Name in your export preset,
   including upper and lower case. It cannot be changed later.
   When you make the preset in step 4, set a fixed name instead of the default `com.example.$genname`, which follows the project's name.
3. Download `google-services.json` and **save it outside your Godot project folder**. You do not need the Gradle steps that
   the console shows after this; the add-on does them.
4. Open App Distribution, select the app and press Get started.
5. In the Google Cloud console, select the same project and enable the
   [Firebase App Testers API](https://console.cloud.google.com/apis/library/firebaseapptesters.googleapis.com).

> **Why outside the project?** Godot treats a `.json` file as a resource. With "Export all resources", a
> `google-services.json` inside the project goes into every build, store builds too, even when this add-on is off.
> If it has to stay inside, add `*google-services.json` to the exclude filter of **every** preset, and `google-services.json` to `.gitignore`.

## 3. Install the add-on

1. Download the add-on from the [Godot Asset Store](https://store.godotengine.org/asset/youaoi/tester-feedback-for-android/) or the
   [GitHub releases](https://github.com/youaoi/godot-android-tester-feedback/releases/latest), and extract it so that your project has
   the folder `addons/android_tester_feedback`. Keep the `bin` folder: it holds the Android library.
2. Turn on "Tester Feedback for Android" in Project > Project Settings > Plugins. The export options appear only after this.
3. Leave the project setting `input_devices/pointing/emulate_mouse_from_touch` on (the default). The drawing screen needs it.

## 4. Make two export presets

Use one Android preset for testers and another one for the store, so that a tester setting cannot slip into a store build.

| Option | Testers | Store |
| --- | --- | --- |
| Use Gradle Build | On | As you like |
| Export Format | APK | Usually AAB |
| Package > Unique Name | The name registered in Firebase | Your store name |
| `android_tester_feedback/enabled` | **On** | **Off** |
| `android_tester_feedback/google_services_json` | Your `google-services.json` | Empty |

- Sign every tester build with the same key: the debug key for debug builds, or your own release key, which you set in the preset, for release builds. Android does not install an update that has another signature.
- Raise the version code for each release, so that testers and reports can be told apart.
- In scripts and CI you can use the environment variables `ANDROID_TESTER_FEEDBACK=1` and
  `ANDROID_TESTER_FEEDBACK_GOOGLE_SERVICES_JSON=/path/to/google-services.json`. They win over the preset, so make
  sure that they are not set when you build for the store.
- Leave the file option empty if your project already puts the Firebase string resources in the build, for example for
  another Firebase plugin. The same values twice can stop the Gradle build.

## 5. Add it to your game

1. Add an `AndroidTesterFeedback` node to a scene that stays loaded, for example your main scene.
2. Add a button for testers, and close the drawing screen with the Android back button:

```gdscript
@onready var feedback: AndroidTesterFeedback = $AndroidTesterFeedback
@onready var feedback_button: Button = $FeedbackButton


func _ready() -> void:
	feedback_button.visible = feedback.is_available()  # Hidden in store builds and on computers
	feedback_button.pressed.connect(feedback.open)
	feedback.failed.connect(func(reason: String) -> void: print("Feedback failed: ", reason))
	print("Feedback: ", feedback.status())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and feedback.is_open():
		feedback.cancel()
```

By default Godot quits the game on the back button. For `cancel()` to be of use, turn off the project setting
`application/config/quit_on_go_back` and handle the button yourself in the rest of the game too.

3. Change `form_notice` and the texts if you need to. For a language that Godot's default font does not cover, set a `theme` with a font that does.

The button is not optional: screenshots are detected only on Android 14 or later, and only when the tester uses the hardware buttons.

## 6. Build and check on a device

1. Export with the tester preset. **Read the log**: an add-on cannot stop an export, so a build with a problem still finishes.
   Look for lines that start with `Tester Feedback for Android:`.
2. Install the APK and read what `status()` printed:

| `status()` | Meaning |
| --- | --- |
| `ready` | The library and the Firebase values are in the build. |
| `plugin_missing` | The library is not in it. See [Troubleshooting](#troubleshooting). |
| `firebase_not_configured` | The library is in it, but the Firebase values are not. |
| `unsupported_platform` | This is not Android. |

3. Take a screenshot with the hardware buttons, or press your button. The drawing screen opens.

`ready` does not check the API of step 2-5 or the tester's account. Only a real report does.

## 7. Send the first report

Firebase accepts a report only for a release that it knows, from an invited tester.

1. In App Distribution, upload the same APK, add yourself as a tester and distribute it.
2. On the device, accept the invitation and install the game **from App Distribution**, not from your computer.
3. Take a screenshot, draw, press Next, sign in with the account that accepted the invitation, and send a comment.
4. The report appears under Tester feedback of that release.

To see the form without a distributed release, use Firebase's developer mode. It **does not send** anything:

```sh
adb shell setprop debug.firebase.appdistro.devmode true   # false turns it off
```

## 8. Check every store build

The Firebase SDK contains self-update code, which Google Play does not allow. Both commands must print `0`,
without an error from `unzip` (macOS and Linux, APK and AAB):

```sh
unzip -p game.aab '*.dex' | grep -ac 'com/google/firebase/appdistribution'
unzip -l game.aab | grep -c 'google-services.json'
```

If an export was interrupted, `android/build/res/values/android_tester_feedback.xml` can remain. The next Android export
with the plugin enabled removes it. Delete it yourself if you disable or remove the plugin.

## Pitfalls in code

- **Do not test the Android library with `has_method()`.** In Godot 4.7 it is always `false` for methods of a Java plugin, so
  a working library looks missing. Use the node's `status()` or `is_available()`. If you call another Java plugin
  yourself, use `has_java_method()`.
- **Do not give a Java plugin the name of a `class_name`.** On Android the singleton hides the script class, and `.new()` fails there.
  It works on a computer, and a release build shows no error. This add-on's class is `AndroidTesterFeedback` and its singleton is
  `AndroidTesterFeedbackLibrary`: use neither name for your own classes or plugins.
- **`closed(true)` does not mean "sent".** The image went to Firebase's form; the tester can still leave the form.
- **Android does not hand over the tester's screenshot.** The add-on captures the game again, so a system dialog or another app is not in the image.
  To keep your own menu out of it, hide the menu before you call `open()`.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| The export options are missing | Is the plugin enabled (step 3)? |
| "Android build template not installed" or "install the Android build template first" | Step 1-4. |
| "no Android client for package ..." in the log | The package name of the preset and of the Firebase app differ, or the path to the file is wrong. |
| `plugin_missing` | Is `enabled` on in the preset you exported, and Use Gradle Build too? Is `ANDROID_TESTER_FEEDBACK` set to something else than `1`? |
| `firebase_not_configured` | Is the file option set? Is there an error in the export log? |
| Gradle reports duplicate resources | Another plugin already provides the Firebase values. Leave the file option empty. |
| A screenshot does nothing | Android 13 or earlier, a gesture instead of the hardware buttons, or `detect_screenshots` is off. Use the button. |
| You cannot draw | `emulate_mouse_from_touch` is off. |
| The texts are empty boxes | The font has no such characters. Set `theme`. |
| Sign-in or sending fails | Is the App Testers API enabled in the same project? Was this build installed from App Distribution? Is it the account that accepted the invitation? Is developer mode off? |
| No notification | The permission was refused. After two refusals the tester has to allow it in the system settings. |
| On an emulator the picture freezes | Try the Compatibility renderer. |
| On an emulator a screenshot is not detected | Use `adb shell input keycombination -t 600 26 25` (Android 14 or later). |

For more details, filter the device log: `adb logcat -s godot AndroidTesterFeedback`.
Do not post `google-services.json`, or a log with a tester's data, in a public issue.
