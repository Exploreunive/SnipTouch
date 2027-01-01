<p align="center"><img src="Assets/SnipTouch.png" width="112" alt="SnipTouch"></p>
<h1 align="center">SnipTouch</h1>
<p align="center">Click your trackpad with two fingers, release, then drag to capture an area in Snipaste.</p>
<p align="center"><a href="README.md">简体中文</a> · <b>English</b> · <a href="https://github.com/Exploreunive/SnipTouch/releases/tag/v1.4.1">Download preview</a> · <a href="PERFORMANCE.md#english">Performance</a> · <a href="LICENSE">MITNA-1.0</a></p>

SnipTouch is an independent macOS menu bar utility. It recognizes one gesture of your choice and asks a running copy of [Snipaste](https://www.snipaste.com/) to start a capture. Your existing screenshot shortcut stays available.

## Take your first screenshot

Requires macOS 13 or later and a built-in Mac trackpad or Apple Magic Trackpad. The download includes Apple silicon and Intel builds. See [test coverage](PERFORMANCE.md#english) for hardware limitations.

> **1.4.1 is an unnotarized preview.** The app has a local ad hoc signature. It has no Apple Developer ID signature or notarization. macOS may block it. Verify the source and checksum, follow [Apple’s security guidance](https://support.apple.com/en-us/102445), or review and build the source locally. Leave system security protections enabled.

1. Install the official **Snipaste** separately at `/Applications/Snipaste.app`. Open it and confirm you can capture an area with Snipaste itself.
2. Download the [universal DMG](https://github.com/Exploreunive/SnipTouch/releases/download/v1.4.1/SnipTouch-1.4.1-universal.dmg) and [SHA256SUMS.txt](https://github.com/Exploreunive/SnipTouch/releases/download/v1.4.1/SHA256SUMS.txt). In the folder containing both files, run `shasum -a 256 -c SHA256SUMS.txt`. Stop if verification fails.
3. Open the DMG, drag **SnipTouch** into Applications, eject the disk image and launch the installed app.
4. Choose **Request Access**. In System Settings → Privacy & Security, look for Accessibility or Device Control & Data Access. Only grant access to apps you trust. Return to SnipTouch and optionally select **Open SnipTouch at login**. Configure Snipaste separately if you want it to open at login too.
5. Place two fingers together near the middle of the trackpad. **Press until it clicks once, then release.** Drag to select an area. Press Esc to cancel. A light tap does nothing by default.

<p align="center"><img src="Assets/Setup-en.png" width="542" alt="Setup example showing Snipaste connected and access pending"></p>

## Open at login

1. Use the viewfinder in the menu bar → **Setup & Help** → **Open SnipTouch at login**. Clear the checkbox to turn it off.
2. If macOS asks for approval, check System Settings → General → Login Items & Extensions. Names vary by macOS version. If status is unavailable, you can add the installed SnipTouch directly under Open at Login.
3. Have **Snipaste** open at login too, using its own preferences or the same Open at Login list. Use one startup method per app. Either app may start first.

A checked, disabled box with “Managed by an external launch agent” means a separate system job started the current process. Manage startup through that job. The standard DMG does not install an extra launch agent.

## Change gestures or restore the icon

Click the viewfinder in the menu bar and choose **Screenshot Gesture**. Pick two, three or four fingers, a tap or a physical click, and one or two repetitions. Only one of the 12 presets is active at a time. It persists across launches.

| Goal | Preset | Possible conflict |
| --- | --- | --- |
| Keep light taps and pinch gestures | Default two-finger click | If a context menu opens, macOS may be sending a secondary click. Try a different preset |
| Capture without pressing down | Two-finger double tap | Attempts to replace Smart Zoom. Pause or quit to restore it |
| Leave two-finger actions alone | Three- or four-finger tap or click | Look Up, three-finger drag, Mission Control or switching desktops |

SnipTouch leaves system gesture settings unchanged. macOS can take priority over some gestures. A light tap can also activate the underlying app. Click modes intercept qualifying clicks, including the first click of a double click. A mouse click made while fingers are touching the trackpad can be hard to distinguish from a trackpad click.

- **Hidden icon** — Open SnipTouch again from Applications or Spotlight. If it was stopped with the icon hidden, open it a second time.
- **Custom launch agents** — Remove your own launchd job separately when uninstalling. Set `SNIPTOUCH_MANAGED_LOGIN` to `1` in a custom job’s environment to show that it manages startup and prevent duplicate registration.
- **No capture** — Choose **Test Snipaste**. If that works, check the preset, pause state and permission, then choose **Recheck Access and Gestures**. Otherwise check that the official Snipaste is running from the expected location.
- **Occasional missed clicks** — Fingers can land separately. Keep both in contact when the trackpad clicks, then release promptly. The default preset triggers on release. A hold of 0.9 seconds or more, movement, a modifier key or another capture within about 0.48 seconds can suppress the action. Lift both fingers fully before clicking again. Keeping them on the surface can suppress the next capture. Try leaving a second between captures.
- **Update or uninstall** — Quit the previous version before replacing it. A changed signature may require fresh permission. To uninstall, disable login launch, quit from the menu, revoke access and move SnipTouch to the Trash.

## Privacy and permissions

The permission can control other apps. SnipTouch subscribes to gestures, scrolling and related pointer events. It does not listen for keyboard input, read the clipboard, store screenshots or upload usage data. It checks the target path and signature and invokes Snipaste’s [documented command-line interface](https://github.com/Snipaste/feedback/wiki/Command-Line-Options) with `snip`. Snipaste handles screen capture and its own screen recording permission. The website button opens a browser.

Preferences stay on your Mac. The menu shows recognition, launch and error counts for the current session. Running `./status.sh` requests a temporary file of local counters. The script removes it after reading. See [measurements and limitations](PERFORMANCE.md#english).

## Build locally

Install Xcode Command Line Tools on a Mac, download and extract the source for your chosen version and run these commands from its root.

```sh
./build.sh
./audit.sh
open build
```

The first command runs the tests and produces `build/SnipTouch.app`. The second runs static analysis and sanitizer tests. To package a DMG, install [uv](https://docs.astral.sh/uv/) and run `./packaging/Release.sh` in a clean checkout. It invokes Swift and a pinned version of dmgbuild, verifies the disk image and writes to `dist/`. It never publishes files.

## License and compatibility

The source is available under [MITNA-1.0](LICENSE) using the [upstream template](https://github.com/Learnmore-smart/mitna/tree/8aa90e8bf7b7dfa25a3311cc9b0eb29ea1aeee5c). Its restrictions distinguish it from standard MIT and place it outside the [OSI Open Source Definition](https://opensource.org/osd).

Ordinary users may run the app independently. Section 2 excludes Anthropic, the related parties it defines and covered services. Do not submit code, assets, documentation or derivatives to Claude, Claude Code or third parties routing to Anthropic models. This covers internal business analysis, training, evaluation, paid services and resale involving those models. Other eligible users may use, modify and distribute the work subject to the full terms, including preserving notices and restrictions. Repository crawler directives signal reserved rights and cannot prevent all access.

This project is independent of Snipaste and has no official endorsement. Snipaste is distributed separately under [its own license](https://www.snipaste.com/eula.html). Its name identifies compatibility. The free edition of Snipaste 2.x is for personal, non-commercial use. Check [Snipaste’s website](https://www.snipaste.com/) for commercial terms.
