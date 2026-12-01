# LayoutSwitch

**English** | [Русский](README.ru.md)

A small macOS menu bar app that switches keyboard layouts with **Ctrl + Shift** or any of your configured shortcuts. It runs in the background and can be built without the full Xcode app.

Version 1.3.1 restores layout shortcuts when Secure Input ends. You can also choose a layout by name from the menu bar.

## Install with Homebrew

With [Homebrew](https://brew.sh/) installed, run:

```sh
brew tap lukdut/layoutswitch https://github.com/lukdut/LayoutSwitch.git
brew install --cask lukdut/layoutswitch/layoutswitch
```

This repository also serves as the Homebrew tap. Keep the explicit URL in the first command. The cask installs the published **Apple Silicon (arm64)** app for **macOS 13 or later** into `/Applications` and verifies its SHA-256 checksum.

Homebrew installs the same ad hoc signed release. You may still need to allow its first launch in **System Settings → Privacy & Security → Open Anyway**, then grant **Input Monitoring**. The app is not notarized by Apple.

If you already installed LayoutSwitch manually, quit it and move the old `LayoutSwitch.app` out of `/Applications` before installing with Homebrew. Your preferences are kept separately.

To update after a new version is added to the cask:

```sh
brew update
brew upgrade --cask lukdut/layoutswitch/layoutswitch
```

## Download

Download the archive, extract it, and move `LayoutSwitch.app` to `/Applications`. Version 1.3.1 requires macOS 13 or later and has a Russian interface. [Download for Apple Silicon](https://github.com/lukdut/LayoutSwitch/releases/download/v1.3.1/LayoutSwitch-1.3.1-macos-arm64.zip) · [Release notes](https://github.com/lukdut/LayoutSwitch/releases/tag/v1.3.1)

The prebuilt app is for **Apple Silicon (arm64)**. On an Intel Mac, build from source using the instructions below. To verify the archive, download the checksum file. [SHA256SUMS.txt](https://github.com/lukdut/LayoutSwitch/releases/download/v1.3.1/SHA256SUMS.txt)

```sh
shasum -a 256 -c SHA256SUMS.txt
```

Run this command in the directory containing both downloaded files.

The app is ad hoc signed and is not notarized by Apple. If macOS blocks the first launch, follow [Apple's instructions for opening apps](https://support.apple.com/en-us/102445) only if you trust the download. After opening the app, grant Input Monitoring access as described below.

## Build from source

Requirements: macOS 13 or later to run the app, and Swift 6.0 or later to build and test it (Xcode 16+ or compatible Command Line Tools). If the tools are missing, install them with `xcode-select --install`.

From the `LayoutSwitch` directory, run:

```sh
./scripts/build.sh
open dist/LayoutSwitch.app
```

The finished app is at `dist/LayoutSwitch.app`. For everyday use, move it to `/Applications` first and launch that copy. The build targets the architecture of the current Mac. No dependencies are downloaded from the internet.

## First launch

To switch to Russian, click LayoutSwitch’s **EN** indicator in the menu bar and choose **Russian** or **Russian – PC** (e.g. **Русская — ПК**). The checkmark shows the active layout. If Russian is missing, choose **Добавить раскладку в macOS…** and add it under **Keyboard → Text Input → Edit… → +**. Manual selection works without Input Monitoring.

1. Click **Request access** (`Запросить доступ`) in the settings window.
2. Open **System Settings → Privacy & Security → Input Monitoring** and enable **LayoutSwitch**. The **Open macOS settings** (`Открыть настройки macOS`) button takes you there. If the app is missing from the list, add the `.app` using the “+” button.
3. If macOS asks you to quit the app, quit and reopen it. Use **Retry connection** (`Повторить подключение`) if needed.
4. Make sure at least two input sources are selected. Press **Ctrl + Shift** and release either key in a regular text field.

Layout shortcuts need only Input Monitoring. To set up automatic text replacement, grant the additional permission described below.

### Text expansion

1. In **Settings → Text expansions** (`Настройки → Текстовые сокращения`), click **Add expansion…** (`Добавить сокращение…`). Enter `lgn` and `my-super-long-login-name-for-a-some-site`, then click **Save** (`Сохранить`).
2. In that section, click **Request access** (`Запросить доступ`) and enable **LayoutSwitch** under **System Settings → Privacy & Security → Accessibility**.
3. In a new TextEdit document, type `lgn`. The full login appears on the final `n`, without a trailing space. Change a rule with **Edit…** (`Изменить…`) or remove it with the trash button.

Triggers match at the start of a word and are case-sensitive. Use letters, digits, and underscores. Give each rule a unique trigger. If you already use `lgn`, a trigger such as `lgn2` would fire `lgn` too early, so the editor flags the conflict. Substitution requires an editable field that supports macOS Accessibility text selection. Secure Input, input methods using IME, and LayoutSwitch’s own window are excluded.

### Input Monitoring after an update

The ad hoc signature changes when the app is rebuilt. macOS may require permission again even if LayoutSwitch is already enabled in Input Monitoring. If quitting and reopening the app does not help:

1. Quit LayoutSwitch from its menu bar menu.
2. In **System Settings → Privacy & Security → Input Monitoring**, select **LayoutSwitch** and remove its entry with “−”.
3. Add `/Applications/LayoutSwitch.app` with “+” and enable it.
4. Reopen LayoutSwitch; if macOS requests a restart, quit and reopen it again.

## Features

- **Multiple shortcuts.** Click **Add shortcut…** (`Добавить сочетание…`), hold your shortcut, and release all keys. Every shortcut cycles through the same selected sources. Use **Edit…** (`Изменить…`) or the trash button for individual entries. Duplicate shortcuts are rejected; at least one shortcut must remain. **Keep only Ctrl + Shift** (`Оставить только Ctrl + Shift`) resets the list. Use two to four modifiers from Ctrl, Shift, Option, and Command, or one to four modifiers with one regular key. Esc cancels recording. Moving focus away from the window also cancels it.
- **Either side of the keyboard.** Left and right Ctrl/Shift/Option/Command keys are equivalent and can be mixed.
- **Input source selection.** Cycle through checked input sources. The numbers on the right show their order. **All layouts** (`Все раскладки`) also includes new sources added in macOS automatically.
- **Pause.** Use the menu bar menu or the switch in settings to pause both layout shortcuts and text expansions. While paused, you can still choose any enabled layout by name or use **Next layout** (`Следующая раскладка`) to cycle through checked sources.
- **Launch at login.** Enable **Launch at macOS login** (`Запускать при входе в macOS`) separately. The app reads its actual status from the system and offers to open system approval settings when needed.
- **Current layout.** Shown in the menu bar and updated when you switch input sources through macOS.
- **Saved settings.** Keyboard shortcuts, text triggers and their replacements, selected sources, and the pause state are stored in the app's UserDefaults (`local.masos.LayoutSwitch`). Settings from version 1.2.2 carry over with an empty text expansion list.

## Shortcut behavior

| Action | Result |
| --- | --- |
| Press Ctrl, then Shift; release either key | One switch immediately on release; releasing the remaining key does not switch again |
| Press Shift, then Ctrl; release in either order | Same behavior |
| Configure Alt + Shift, hold Alt (Option), and repeatedly press and release Shift | One switch per Shift release; holding Shift and repeatedly pressing and releasing Alt also works |
| Hold Ctrl + Shift | No switch until release |
| Start Ctrl + Shift while the previous typed letter is still held | Switch once when Ctrl or Shift is released; releasing the previous letter itself does not switch |
| Press Ctrl + Shift + a letter | No switch; the active app receives the shortcut |
| Hold Ctrl + Shift, release Ctrl, then press a letter while holding Shift | The layout already switched on Ctrl release; the letter does not trigger another switch |
| Add Option, Command, or Fn before releasing a shortcut key | No switch if the extra modifier is not part of the configured shortcut |
| Click, drag, or scroll before releasing a shortcut key | No switch |
| Configure Ctrl + Option + Space | One switch when Ctrl, Option, or Space is released; pressing and releasing it again while holding the other keys switches again |
| Start the app while keys are already held | Release them first; the next gesture can switch layouts |

With overlapping shortcuts, such as Ctrl + Shift and Ctrl + Shift + Space, completing the larger chord switches once. Releasing its remaining keys does not trigger the smaller chord. After a successful switch, you can use another configured shortcut while holding a shared modifier.

During fast typing, printable keys, Space, and Backspace pressed without modifiers or with Shift alone before the shortcut starts may remain held. They neither block switching nor count as the shortcut's own key. A gesture starts with Ctrl, Option, or Command; for a Shift + key shortcut, it starts with Shift. Auto-repeat from Delete / Backspace (⌫) held before the gesture also does not block switching. A fresh unrelated key press after the gesture starts, including Delete, and repeats of other unrelated keys still cancel the attempt. Events continue to reach the active app, including Delete repeats with the current modifiers. Arrow keys, Return, Tab, Escape, and function keys do not count as preceding typing. Keys held at startup or when monitoring resumes must still be released first.

To switch again, complete the chord again and release any of its keys. After a successful switch, if only Shift remains held, you can type a capital letter and use the shortcut again without releasing Shift. This applies once the shortcut's regular key, if any, is released; Shift + key shortcuts still treat Shift as the start of the gesture. New unrelated keys pressed while Ctrl, Option, or Command remains held, and mouse actions during a gesture, still cancel switching.

After a cancelled gesture, release all modifiers, the shortcut's own and conflicting keys, and mouse buttons before trying again. Keys from preceding typing may remain held. If you configure a layout shortcut with a regular key, the active app also receives it, so choose an unused combination. Letters shown during recording refer to **physical English keyboard positions**, regardless of the current input language.

Caps Lock and Fn cannot be assigned as shortcuts. An already enabled Caps Lock does not interfere; pressing Caps Lock before releasing a shortcut key cancels switching. F1–F16 can be recorded when the keyboard sends regular function keys without holding Fn. Media keys are not supported.

## macOS limitations

- **Secure Input.** LayoutSwitch pauses its shortcuts and text expansions while another app protects keyboard input. Its menu and settings show a possible owner when macOS provides one. The name can be stale. LayoutSwitch rechecks the system flag when an app quits, focus changes, or you open its menu. To switch layouts while typing, press the macOS shortcut for the previously used input source (default **Control + Space**), or choose a layout by name in the LayoutSwitch menu. To check or change the system shortcut, open **System Settings → Keyboard → Keyboard Shortcuts → Input Sources**. LayoutSwitch resumes when Secure Input ends. [Apple’s guide to switching input sources](https://support.apple.com/en-gb/guide/mac-help/-mchlp1406/mac)
- **Complex input methods.** The app selects enabled, selectable sources, including IME modes. Finish composing Chinese or Japanese characters before switching: handling of unfinished composition depends on the input method and macOS version. This version has no special composition handling.
- **System shortcut conflicts.** A shortcut reserved by macOS may perform a system action or never reach the app. Choose another combination when recording.
- **Local signing.** The app in the 1.3.1 archive uses an ad hoc signature, which is also the build script’s default. For more stable trust across rebuilds, use `CODESIGN_IDENTITY="your certificate name" ./scripts/build.sh`. Rebuilding, moving the app, or changing its signature may require granting permission again. The script does not automatically perform Developer ID signing or notarization.
- **One running copy.** A second process with the same bundle ID exits so that one gesture does not switch layouts twice.

## Development and verification

```sh
# Test shortcut recognition, text expansion, settings, recording, and input source cycling
./scripts/swift.sh test

# Debug build
./scripts/swift.sh build

# Optimized .app bundle with an icon and local signature
./scripts/build.sh

# Diagnostics without requesting permission or changing the input source
dist/LayoutSwitch.app/Contents/MacOS/LayoutSwitch --diagnose
```

Diagnostics print JSON with the app and diagnostics versions, the process's Input Monitoring permission, Secure Input state, current source, and available sources. Launch the `.app` to test global shortcuts: running its executable from Terminal may use a different macOS permission context.

To collect a report to share, run `scripts/collect-diagnostics.command` (named `Собрать диагностику.command` in the build archive). It saves `LayoutSwitch-diagnostics-…txt` on the Desktop with the app version from `/Applications`, a diagnostic snapshot, and the last hour of system logs. Version information is included even if the log contains no events.

Shortcut switches taking at least 100 ms after the key release that triggered them write timing information to the system log: event delivery (`delivery`), waiting to run the handler (`queue`), and switching (`switch`). A following `Switch phases` entry breaks down `switch`: reading the current source (`readCurrent`), validating sources and finding the next one (`prepare`), the system selection call (`select`), reading back the result or refreshing the cache after an error (`confirm`), and updating LayoutSwitch's UI (`publish`). To view these entries from the last 10 minutes:

```sh
/usr/bin/log show --last 10m --style compact --predicate 'subsystem == "local.masos.LayoutSwitch" AND category == "SwitchLatency"'
```

These entries contain durations and monitoring interruption reasons, with no typed text or key codes. Monitoring state changes use the same subsystem's `Monitoring` category to distinguish delays from pauses caused by permissions or Secure Input. Timing ends after the selection call and LayoutSwitch's indicator update; the other app may finish applying the layout later.

For a shortcut that never switches the layout, check all categories:

```sh
/usr/bin/log show --last 10m --style compact --predicate 'subsystem == "local.masos.LayoutSwitch"'
```

The `Shortcut` category records recognition, cancellation, and selection outcomes. Cancellation reasons are `otherKey` for an unrelated key or auto-repeat during the shortcut (except repeats of an already-held ⌫), or an earlier action such as an arrow key or Ctrl shortcut; `extraModifier` for an additional modifier; `pointerAction` for a mouse button; `otherAction` for actions such as scrolling; `unexpectedKeyRelease` for a release with no observed press; and `heldAtReset` for keys or buttons held when monitoring starts or resets. A recognized shortcut cancelled by a monitoring state change is logged separately.

The result is `confirmed` when the source read after selection matches the target, `unconfirmed` when the system call succeeded but the current source does not yet match, `failed` for a system error, or `unavailable` when no next source is available. `unconfirmed` alone does not prove failure: the source may change later. Ordinary typing does not generate shortcut entries.

Build caches stay in `.build`. The `scripts/swift.sh` wrapper disables SwiftPM's nested sandbox so builds work in restricted development environments. The package has no external dependencies, plugins, or network requests.

For each release, update `version` and `sha256` in `Casks/layoutswitch.rb` to match the published archive. Homebrew uses this version for upgrades.

### Project structure

```text
Sources/ShortcutCore/      shortcut recognition and recording, input source cycling
Sources/LayoutSwitch/     CGEventTap, TIS, preferences, SwiftUI, and the menu bar app
Tests/ShortcutCoreTests/   tests without global input or system permissions
Tests/LayoutSwitchTests/   source cache and switching tests with a fake system API
Casks/layoutswitch.rb     Homebrew installation from GitHub Releases
Resources/Info.plist       app bundle configuration
scripts/                  build scripts and AppKit icon generation
dist/LayoutSwitch.app     build output (not tracked in Git)
```

Layout shortcuts use modifier flags, key codes, and mouse actions on the main run loop. With layout shortcuts alone, the event tap is passive (`.listenOnly`). Configuring text expansions and granting Accessibility enables an active tap. On a match, LayoutSwitch uses Accessibility to verify the trigger prefix immediately before the cursor and select it, then sends the replacement as Unicode keyboard input. The clipboard is preserved.

Shortcut state is separate from AppKit and TIS. Input source selection runs outside the event callback in the run loop's common modes, which also run while the menu is open. An unfinished gesture is reset when the tap is disabled, the Mac sleeps, the session changes, or Secure Input is detected.

`TISSelectInputSource` selects an input source directly. The source list and system handles are cached and refreshed when enabled sources change, the app becomes active, the Mac wakes, or the user requests a refresh. Normal switching reads the current source and checks selected sources' availability without rebuilding the list. An insufficient list, an unavailable source, or a selection error refreshes the cache. Selection notifications update only the current source; an unknown source triggers a list refresh. If fewer than two checked sources are available, the app does not substitute unchecked sources.

Permission is checked with [CGPreflightListenEventAccess](https://developer.apple.com/documentation/coregraphics/cgpreflightlisteneventaccess()) and requested with [CGRequestListenEventAccess](https://developer.apple.com/documentation/coregraphics/cgrequestlisteneventaccess()). Launch at login uses [SMAppService.mainApp](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp) and [register()](https://developer.apple.com/documentation/servicemanagement/smappservice/register()). TIS documentation is also available in `TextInputSources.h` in the local macOS SDK.

Text expansion compares typed characters with the configured triggers in memory. Only rules saved in settings persist. The app keeps no typing history and sends no data over the network. Diagnostic entries omit typed text, triggers, and replacement values.

### Manual checks

1. Grant Input Monitoring and test Ctrl + Shift in TextEdit with English and Russian layouts, using both sides of the keyboard and different press/release orders.
2. Test Ctrl + Shift + an arrow or letter in an editor: the editor's action should work and the layout should stay unchanged.
3. Hold the shortcut, then release any of its keys: one switch. Releasing the remaining keys must not switch again. With Alt + Shift, repeatedly press and release Shift while holding Alt, then try the reverse: each release switches layouts. Check cancellation by clicking and scrolling before releasing a key.
4. Add two shortcuts, edit and remove entries, and try saving a duplicate. Cancel recording with Esc and by switching windows. Restart the app and check that the list persists. Check an upgrade from a single saved shortcut. Test overlapping shortcuts for double switches and alternate shortcuts while holding a shared modifier.
5. Select two of three sources, remove one in macOS, and check that the app shows a warning without switching to an unchecked source.
6. Test pause and sleep/wake. Enable Terminal’s Secure Keyboard Entry with English active. Open the LayoutSwitch menu and check the Secure Input status and app name if available. Choose Russian by name, verify its checkmark, and type a few letters in Terminal. Switch back using the macOS input-source shortcut. Disable Secure Keyboard Entry and verify that the LayoutSwitch shortcut works again.
7. Enable launch at login and check it in System Settings; disable it if you do not need it.
8. Switch several times quickly, then repeat after switching with the macOS shortcut and while LayoutSwitch's menu is open. Check the `SwitchLatency` log if a switch feels slow.
9. If a switch is missed entirely, check `Shortcut` and `Monitoring`. Retry after releasing all keys and stopping scrolling, then compare with switching during fast typing.
10. Hold the last typed letter while pressing and releasing Ctrl + Shift: expect one switch, regardless of whether the letter or modifiers are released first. Repeat with a capital letter typed with Shift. A new letter or arrow pressed after Ctrl must still cancel switching.
11. Switch with Ctrl + Shift, release Ctrl but keep Shift held, type and release a letter, then press and release Ctrl again: both shortcuts should switch layouts. Repeat with Alt + Shift. Also hold a letter from preceding typing, cancel a shortcut with an arrow key, release the arrow and all modifiers, then retry the shortcut while still holding the preceding letter: the new attempt should work.
12. Hold Delete (⌫) until it repeats, press Ctrl, then Shift, and release either shortcut key: expect one switch even if Delete is still repeating. Repeat with Alt + Shift. Pressing Ctrl or Alt first and only then starting Delete must still prevent switching.

13. Set up the `lgn` example above, copy some text, and expand the trigger in TextEdit. Check the full replacement and paste the earlier clipboard contents. Type `xlgn` and `LGN` to check the word boundary and case. Pause and type `lgn` again to check that it stays literal.
14. Edit the replacement, restart LayoutSwitch, and try the trigger again. Delete the rule and confirm that typing `lgn` leaves it as typed. Verify layout switching with the text expansion list empty and with Accessibility disabled.
15. With the `lgn` rule saved, open Codex and type it in the empty message field. Check that the full login appears without submitting the message. Repeat after switching from IDEA back to Codex.

Automated tests cover logic without generating global events. Permissions, hardware event delivery, IME behavior, and login need to be verified on the Mac where the app will run.

## Uninstall

For a Homebrew installation, first disable launch at login in the app, then run:

```sh
brew uninstall --cask lukdut/layoutswitch/layoutswitch
```

This keeps your preferences. To remove preferences too, use `brew uninstall --cask --zap lukdut/layoutswitch/layoutswitch` instead. If you no longer need the tap, remove it with `brew untap lukdut/layoutswitch` after uninstalling the app.

For a manual installation:

Disable launch at login in the app's settings, choose **Quit LayoutSwitch** (`Завершить LayoutSwitch`), and delete the `.app`. If needed, remove LayoutSwitch from the Input Monitoring and Accessibility lists in System Settings.
