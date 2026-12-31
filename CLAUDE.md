# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

IBKey is a Vietnamese input method (Telex, Simple Telex) for macOS 13+ on Intel and Apple silicon, built on InputMethodKit so that it needs no Accessibility permission. Building needs Xcode and Rust with the `aarch64-apple-darwin` and `x86_64-apple-darwin` targets.

## Commands

Run from the repository root.

```sh
./test.sh                        # everything: Rust tests, Swift-to-C smoke test, app tests
(cd core && cargo test)          # engine only
(cd core && cargo test -p ibkey-core --test typing undo_marks)   # one Rust test
macos/test.sh                    # app tests: two programs, no test filter
core/ibkey-ffi/swift-smoke.sh    # static library called from Swift
(cd core && cargo run --example type -- "tieengs Vieetj")        # try keys in the engine
macos/build.sh                   # universal macos/build/IBKey.app, ad-hoc signed unless CODESIGN_IDENTITY is set
macos/package.sh                 # build, then macos/build/IBKey-<version>.pkg and its .sha256
macos/install.sh                 # build, kill the running IBKey, replace the copy in ~/Library/Input Methods
```

There is no Xcode project or Swift package: the scripts call `swiftc` directly, through `macos/common.sh`, which also builds the Rust static library first. Tests build for this computer's architecture only.

## Architecture

A key press goes through these layers:

1. `macos/Sources/InputController.swift`: the IMK controller, one per text client. It passes keys through during secure input (passwords) and writes to the client through the `TextTarget` protocol.
2. `macos/Sources/Composer.swift`: turns `NSEvent`s into session calls (shortcuts and non-printable keys end the word, Ctrl+Shift toggles VI/EN) and applies changed settings on the next event.
3. `core/ibkey-ffi`: the C interface. `include/ibkey.h` is written by hand and imported as the Swift bridging header.
4. `core/ibkey-core/src/session.rs`: keeps the unfinished word as preedit and decides what to commit and whether the key is consumed. The response order is fixed: insert `commit`, then show `preedit` as marked text.
5. `engine.rs`: the state machine. It only returns an `Edit` (characters to delete, text to add). Empty `text` after a key press means "insert the typed key as is".

Around that, in `macos/Sources`:

- `main.swift`: handles `--register` and `--check`, then starts the IMK server itself (so no SwiftUI `App` or `Settings` scene). Reopening IBKey.app, or a launch while it is not enabled, opens the settings window.
- `SettingsWindow.swift` (an AppKit split view, so that the sidebar and title bar get the system's material on every macOS version), `SettingsView.swift` (the SwiftUI sidebar and tabs; anything newer than macOS 13 needs a fallback), `SettingsModel.swift` (the non-UI part, tested). Single settings are `@AppStorage` with `Settings.Key`. `Settings.modeDidChange` belongs to `StatusItem`; observe anything else separately. There is no main menu, so the window handles ⌘W and ⌘Q itself, and must only close.
- `Diagnostics.swift`: `collect` reads the system, `evaluate` is pure, `perform` changes things and only runs on a click.

`macos/Installer` holds the per-user package. Its `postinstall` runs `--register`, then opens the app so that the launch check can guide the user; neither may fail the installation. Pushing a tag `v<version>` releases.

`input.rs` maps keys to actions per method, `syllable.rs` and `tables.rs` define which Vietnamese syllables are valid.

### Engine

The engine is a Rust port of UniKey's `ukengine`, and `engine.rs` follows the C++ control flow function by function on purpose. Keep that correspondence rather than restructuring it. Its quirks can be intentional: for example `Session::key` feeds digits to the engine even with nothing to compose, so that "5as" does not become "5á".

`tests/behaviour.rs` hashes the output of `Engine` over hundreds of thousands of key sequences, matched against the original. A hash mismatch means behaviour changed. If that is intended, first add examples to `tests/typing.rs`, then update the hashes. `tests/telex.txt` is test data from fcitx5-unikey.

Known limitation: with syllable checking on, *oóc* and *oòng* (soóc, xoong) take no tone, as in the original.

`ibkey-core` has no dependencies and forbids `unsafe`; `unsafe` belongs in `ibkey-ffi`.

### Changes that span files

- **A config field or typing method**: `Config` (`engine.rs`), `ibk_config` and its conversions (`ibkey-ffi/src/lib.rs`), `include/ibkey.h`, then `Settings.swift` (a `Key`, the registered default, the property), the change check in `Composer.applySettings` and a control in `SettingsView.swift`. Defaults come from Rust through `ibk_default_config()`.
- **A menu item**: `settingsMenu` and the `SettingsActions` protocol, implemented by both `InputController` (input menu; IMK sends actions to the controller) and `StatusItem` (menu bar). InputMethodKit ignores `isEnabled` in the input menu: to grey an item out, give it no action.
- **A new Swift file with tested logic, or used by one**: add it to the file lists in `macos/test.sh` (`Tests/main.swift`, or `Tests/diagnostics.swift` for `Diagnostics` alone). `build.sh` picks up `Sources/*.swift` by itself, the tests do not.

The mode (VI/EN) is remembered per application in `UserDefaults`. In an excluded application (`ExcludedApps`) `settings.vietnamese` reads false and ignores writes, and both shortcuts are inert, so the remembered mode is untouched; read `vietnamese` rather than the stored values. `StatusItem` observes those keys and also tracks the frontmost app, because apps without a focused text field never reach the input controller.

## Conventions

- The README and user-facing strings are in Vietnamese; code comments are in English.
- The license is GPL-2.0-or-later. Source files carry SPDX headers, and ported files keep the original authors' copyright lines (see `NOTICE`).
