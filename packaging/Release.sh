#!/bin/sh
# Run from a clean checkout. This script never uploads files or modifies an installed app.
set -eu
cd "$(dirname "$0")/.."
./packaging/TestLicense.sh
./packaging/TestPublic.sh
./build.sh
./audit.sh
version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
name="SnipTouch-$version-universal.dmg"
mkdir -p dist
stage=$(mktemp -d "$PWD/build/release.XXXXXXXX")
mount="$stage/mounted"
mkdir "$mount"
cleanup() {
    if [ -d "$mount/SnipTouch.app" ]; then hdiutil detach "$mount"; fi
    rmdir "$mount" "$stage" 2>/dev/null || true
}
trap cleanup EXIT
xcrun swiftc packaging/Backdrop.swift -o build/Backdrop
build/Backdrop
uvx --python 3.13 dmgbuild==2.0.0 -s packaging/dmg_settings.py SnipTouch "$stage/$name"
hdiutil verify "$stage/$name"
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$stage/$name"
test "$(readlink "$mount/Applications")" = /Applications
codesign --verify --deep --strict --verbose=2 "$mount/SnipTouch.app"
cmp LICENSE "$mount/SnipTouch.app/Contents/Resources/License.txt"
diff -qr build/SnipTouch.app "$mount/SnipTouch.app"
hdiutil detach "$mount"
mv "$stage/$name" "dist/$name"
(cd dist && shasum -a 256 "$name" > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
