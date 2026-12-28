# Tester Feedback for Android

English | [日本語](README.ja.md)

Let Android testers take a screenshot, draw on it, and send it to you through
[Firebase App Distribution](https://firebase.google.com/docs/app-distribution/collect-feedback-from-testers).

This is an unofficial add-on. It is not made or endorsed by Google or the Godot Foundation.

**Status: 0.1.0.** Sending a report was verified on one real device, a Pixel 10 with Android 17. The Firebase SDK it uses is a beta.

## How it works

1. The tester takes a screenshot, or presses a button in your game.
2. The drawing screen opens. The tester circles the problem and presses Next.
3. Firebase shows its form. The tester writes a comment and sends it. Firebase asks for a Google sign-in when needed.
4. The report appears in the Firebase console, under App Distribution.

## Requirements

- Godot 4.7 with the Android build template (Gradle build).
- A Firebase project with App Distribution, and the Firebase App Testers API enabled.
- Testers who install the build through App Distribution.
- The project setting "Emulate Mouse From Touch" on (the default). The drawing screen needs it.
- Automatic detection needs Android 14 or later, and the hardware button screenshot. On other devices, call `open()` from a button.

## Set up

This is the short version. The [installation manual](INSTALL.md) has every step, from the Firebase project to the first report, and a troubleshooting table.

1. Copy `addons/android_tester_feedback` to your project and enable the plugin.
2. In the Android export preset for testers, turn on `android_tester_feedback/enabled` and select your `google-services.json`. Keep that file outside the project folder: Godot packs a `.json` file inside it into every build. Do not commit it to a public repository.
3. Add an `AndroidTesterFeedback` node to a scene that stays loaded.
4. Add a button for devices that cannot detect screenshots:

```gdscript
if feedback.is_available():
    feedback_button.show()
    feedback_button.pressed.connect(feedback.open)
```

Set `show_notification` to also offer Firebase's feedback notification. Android 13 or later then asks for the
notification permission when the game starts. After two refusals Android does not ask again; the tester has to
turn notifications on in the system settings. `notification_result` tells you the outcome.

In scripts and CI, the environment variables `ANDROID_TESTER_FEEDBACK` (`1` is on, any other value, even an empty one, is off) and
`ANDROID_TESTER_FEEDBACK_GOOGLE_SERVICES_JSON` (a path) override the preset.

**Keep the option off for store builds.** The SDK contains self-update code, which Google Play does not allow.
The add-on removes the SDK's install and storage permissions, unless your export preset asks for them.
When the option is off, the add-on puts no library, permission or Firebase value in the build.
The [manual](INSTALL.md#8-check-every-store-build) shows how to check a store build.
The values from `google-services.json` are written to `android/build` during the export and removed after it.
An export cannot be stopped by an add-on: check the log for errors, and check `status()` in the build.
Leave the file option empty if your project already provides the Firebase string resources.

## API

| Member | Use |
| --- | --- |
| `is_available()` | Whether feedback can be sent in this build. |
| `open()` | Capture the game and open the drawing screen. |
| `open_with_image(image)` | Open it with your own image. |
| `cancel()` | Close it. Call this for the Android back button. |
| `status()` | `ready`, `unsupported_platform`, `plugin_missing` or `firebase_not_configured`. |
| `can_detect_screenshots()` | Whether this device reports screenshots. |
| `opened`, `closed(submitted)`, `failed(reason)`, `notification_result(result)` | Signals. |

`closed(true)` means that the image went to Firebase's form, not that the report was sent.

Properties: `detect_screenshots`, `show_notification`, `form_notice`, `pause_while_open`.
Texts, colors, the theme and the notice above the comment field are properties of the node.
Android does not give the screenshot to the app, so the add-on captures the game's own image.

## Privacy

A report contains the image, the comment and the tester's account. Say so in `form_notice`.
The last image stays in the app's private storage until the next report or the next start of the game.

Firebase stores tester names, email addresses, device and installation IDs, and the feedback itself until
you ask for deletion. See [Privacy and Security in Firebase](https://firebase.google.com/support/privacy).
Tell your testers, and do not put their screenshots or comments in a public place such as a GitHub issue.

## License

MIT. See `LICENSE.md`. The Firebase SDK is downloaded by Gradle and has its own license.
Android and Firebase are trademarks of Google LLC.
