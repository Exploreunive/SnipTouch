<p align="center"><img src="Resources/SnipTouch.png" width="112" alt="SnipTouch"></p>
<h1 align="center">SnipTouch</h1>
<p align="center">Click your trackpad with two fingers, release, then drag to capture an area in Snipaste.</p>
<p align="center"><a href="README.md">简体中文</a> · <b>English</b> · <a href="https://github.com/Exploreunive/SnipTouch/releases/tag/v1.4.3">Download preview</a> · <a href="docs/PERFORMANCE.md#english">Performance</a> · <a href="LICENSE">MITNA-1.0</a></p>

SnipTouch is an independent macOS menu bar utility. It recognizes one gesture of your choice and asks a running copy of [Snipaste](https://www.snipaste.com/) to start a capture. Your existing screenshot shortcut stays available.

Version 1.4.3 keeps the existing gesture rules. Once connected, SnipTouch stops observing the list of running apps and watches for Snipaste to quit. It then waits for Snipaste to launch again. Monitoring stops while paused or asleep and resumes with a fresh check.

## Two-finger click test in 1.4.3

The tester saw the Snipaste selection overlay on every two-finger click in this session (**100% reported success**). During a 45-second sample with pauses between clicks, SnipTouch recognized 6 clicks and launched the capture command 6 times.

SnipTouch averaged **0.79% of one CPU core** and **3.19 mW** of estimated process power. Its memory footprint ranged from **13.77 to 13.88 MiB**. In a separate 60-second idle test, estimated process power averaged **0.018 mW**. [See the measurements and limitations](docs/PERFORMANCE.md#english).

## Take your first screenshot

Requires macOS 13 or later and a built-in Mac trackpad or Apple Magic Trackpad. The download includes Apple silicon and Intel builds. See [test coverage](docs/PERFORMANCE.md#english) for hardware limitations.

> **1.4.3 is an unnotarized preview.** The app has a local ad hoc signature. It has no Apple Developer ID signature or notarization. macOS may block it. Verify the source and checksum, follow [Apple’s security guidance](https://support.apple.com/en-us/102445), or review and build the source locally. Leave system security protections enabled.

1. Install the official **Snipaste** separately at `/Applications/Snipaste.app`. Open it and confirm you can capture an area with Snipaste itself.
2. Download the [universal DMG](https://github.com/Exploreunive/SnipTouch/releases/download/v1.4.3/SnipTouch-1.4.3-universal.dmg) and [SHA256SUMS.txt](https://github.com/Exploreunive/SnipTouch/releases/download/v1.4.3/SHA256SUMS.txt). In the folder containing both files, run `shasum -a 256 -c SHA256SUMS.txt`. Stop if verification fails.
3. Open the DMG, drag **SnipTouch** into Applications, eject the disk image and launch the installed app.
4. Choose **Request Access**. In System Settings → Privacy & Security, look for Accessibility or Device Control & Data Access. Only grant access to apps you trust. Return to SnipTouch and optionally select **Open SnipTouch at login**. Configure Snipaste separately if you want it to open at login too.
5. Place two fingers together near the middle of the trackpad. **Press until it clicks once, then release.** Drag to select an area. Press Esc to cancel. A light tap does nothing by default.

<p align="center"><img src="docs/images/Setup-en.png" width="542" alt="Setup example showing Snipaste connected and access pending"></p>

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
- **Missed clicks** — Fingers can land separately. Both should already be in contact when the click occurs. The default preset fires on release. For a stationary two-finger trackpad click, the latest valid contact frame can be up to 1.2 seconds old. Holding for 0.9 seconds, using a modifier, scrolling or clicking too soon can cancel a capture.
- **Clicking as fingers land** — A two-finger contact can briefly appear as a single touch. The default preset checks for a stable pair in the last 55 ms, with one touch ending within the last 35 ms. The remaining finger must stay in place and the same trackpad must report two contacts again before release. If it does not, an otherwise ordinary click goes back to the window on release. A click with only single-finger history passes through immediately.
- **Repeated clicks** — In the default preset, stationary fingers can stay on the surface for another distinct trackpad click more than 0.25 seconds after the last trigger. Other presets keep their 0.48-second guard.
- **Scrolling and dragging** — Scroll, pinch, rotate and swipe events pass through. For a potential capture the app temporarily keeps one press in memory. When a drag moves the pointer at least two screen points, it delivers that original press before forwarding the drag and release. Tiny movements can still look like a click. For precision work you can use a single-finger drag or an existing three-finger drag.
- **Update or uninstall** — Quit the previous version before replacing it. A changed signature may require fresh permission. To uninstall, disable login launch, quit from the menu, revoke access and move SnipTouch to the Trash.

## Privacy and permissions

The permission can control other apps. SnipTouch subscribes to gestures, scrolling and related pointer events. It does not listen for keyboard input, read the clipboard, store screenshots or upload usage data. It checks the target path and signature and invokes Snipaste’s [documented command-line interface](https://github.com/Snipaste/feedback/wiki/Command-Line-Options) with `snip`. Snipaste handles screen capture and its own screen recording permission. The website button opens a browser.

Preferences stay on your Mac. The menu shows recognition, launch and error counts for the current session. Running `./Tools/status.sh` requests a temporary file of local counters. The script removes it after reading. See [measurements and limitations](docs/PERFORMANCE.md#english).

## Source layout

| Directory | Where to start |
| --- | --- |
| [Sources/SnipTouch](Sources/SnipTouch/) | [App entry point](Sources/SnipTouch/SnipTouch.m), [gesture rules](Sources/SnipTouch/GestureGate.h) and [Snipaste process monitoring](Sources/SnipTouch/TargetMonitor.m) |
| [Resources](Resources/) | App metadata, icon and localized text |
| [Tests](Tests/) | Gesture, process lifecycle and setup window tests |
| [Tools](Tools/) | Status checks, power measurements and gesture benchmarks |
| [packaging](packaging/) | DMG creation and release checks |
| [docs](docs/) | [Performance and tests](docs/PERFORMANCE.md#english), [release notes](docs/RELEASE.md#english) and screenshots |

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
