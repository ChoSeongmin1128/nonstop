# Contributing

Bug reports, fixes, and translation corrections are welcome. For a new feature, please open an issue first.

## Build and test

You need Xcode 27.3 on macOS 27.3 or later.

```bash
swift test
```

The tests use fakes for the helper, power, and display controls. They do not change your sleep setting.

To build the app you also need a Developer ID Application certificate:

```bash
Scripts/build-app.sh
```

This creates `.work/build/Nonstop.app` and does not install it. If you have more than one certificate, set `SIGN_IDENTITY` to the SHA-1 hash of the one to use. `security find-identity -v -p codesigning` lists them.

## Translations

All text is in one file: [`Resources/Localizable.xcstrings`](Resources/Localizable.xcstrings). Japanese and Simplified Chinese are waiting for review by native speakers, so corrections are especially welcome.

1. Open the file in Xcode, or edit the JSON directly on GitHub.
2. Change the text for your language. Keep placeholders such as `%@` and `%lld`.
3. Use the words macOS itself uses in your language, and keep labels short.
4. Open a pull request. If the reason for a change is not obvious, add a line about it.

## Pull requests

- Keep each pull request to one change.
- Run `swift test` before you open it.
- Say what you checked on a real Mac, and with which macOS version, if the change affects sleep, displays, or the helper.

By contributing, you agree that your work is licensed under [GPL-3.0](LICENSE).
