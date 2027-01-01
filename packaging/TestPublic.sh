#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
test "$(plutil -extract CFBundleIdentifier raw -o - Info.plist)" = "org.sniptouch.SnipTouch"
test "$(plutil -extract CFBundleIconFile raw -o - Info.plist)" = "SnipTouch.icns"
test -s Assets/SnipTouch.png
if grep -E 'dlsym\(|IOHIDEvent|AppleMultitouchTrackpadHIDEventDriver' SnipTouch.m; then exit 1; fi
grep -q 'kCGMouseEventNumber' SnipTouch.m
grep -q 'showSetup:' SnipTouch.m
grep -q 'ServiceManagement' build.sh
printf '%s\n' 'Public API and distribution checks: PASS'
