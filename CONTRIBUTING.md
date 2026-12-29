# Contributing

Bug reports and pull requests are welcome.

## Before you start

- Open an issue first for a new feature.
- Keep this rule: when the export option is off, the add-on puts no library, permission or Firebase value
  in the build.
- Never commit `google-services.json`, keys, or testers' screenshots, comments or addresses.

## Check your change

```sh
GODOT=/path/to/godot scripts/test.sh
```

The result is the last line:
it must end with `0 failed`.

After a change in `android_plugin`, rebuild the library and commit the new AAR files:

```sh
JAVA_HOME=/path/to/jdk17 ANDROID_HOME=/path/to/sdk scripts/build_library.sh
```

## Release (maintainer)

1. Set the new version in `addons/android_tester_feedback/plugin.cfg` and add its section to `CHANGELOG.md`.
2. Push a tag such as `v0.2.0`. The Release workflow builds the ZIP and its SHA-256 and saves a draft release.
3. Check the draft and publish it. Upload the same ZIP to the Godot Asset Store.

The repository is in English. Change `README.md` and `README.ja.md` together, and the two installation
manuals together. If you cannot write Japanese, say so in the pull request.
