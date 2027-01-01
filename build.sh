#!/bin/sh
set -eu
cd "$(dirname "$0")"
umask 022
bundle=build/SnipTouch.app
contents="$bundle/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cc() { xcrun clang -Wall -Wextra -Werror -O2 -mmacosx-version-min=13.0 "$@"; }
objc() {
    cc -Wno-unused-parameter -fobjc-arc -fblocks "$@" -framework Cocoa \
       -framework ApplicationServices -framework ServiceManagement -framework Security
}
for suite in GateTests Regression PresetTests StressTests; do
    cc -std=c11 "$suite.c" -o "build/$suite"
    "build/$suite"
done
for suite in LifecycleTests RoutingTests CommandTests InterceptTests PressTests GestureModeTests FirstRunTests; do
    objc "$suite.m" -o "build/$suite"
    "build/$suite"
done
cc Impact.c -o build/impact
plutil -lint Info.plist
cp Info.plist "$contents/Info.plist"
cp LICENSE "$contents/Resources/License.txt"
cp -R Resources/*.lproj "$contents/Resources/"
./packaging/Icon.sh "$contents/Resources/SnipTouch.icns"
objc -arch arm64 -arch x86_64 SnipTouch.m -o "$contents/MacOS/SnipTouch"
for arch in arm64 x86_64; do lipo "$contents/MacOS/SnipTouch" -verify_arch "$arch"; done
if [ -n "${SIGNING_IDENTITY:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$bundle"
else
    codesign --force --options runtime --timestamp=none --sign - "$bundle"
fi
codesign --verify --strict --verbose=2 "$bundle"
