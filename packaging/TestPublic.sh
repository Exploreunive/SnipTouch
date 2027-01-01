#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
test "$(plutil -extract CFBundleIdentifier raw -o - Resources/Info.plist)" = "org.sniptouch.SnipTouch"
test "$(plutil -extract CFBundleIconFile raw -o - Resources/Info.plist)" = "SnipTouch.icns"
test -s Resources/SnipTouch.png
if grep -E 'dlsym\(|IOHIDEvent|AppleMultitouchTrackpadHIDEventDriver' Sources/SnipTouch/*.m Sources/SnipTouch/*.h; then exit 1; fi
grep -q 'kCGMouseEventNumber' Sources/SnipTouch/SnipTouch.m
grep -q 'showSetup:' Sources/SnipTouch/SnipTouch.m
grep -q 'ServiceManagement' build.sh
printf '%s\n' 'Public API and distribution checks: PASS'
