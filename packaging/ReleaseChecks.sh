#!/bin/sh
# Read-only checks for an assembled macOS app and a clean source export.
set -eu
export LC_ALL=C

fail() {
    printf 'Release check failed: %s\n' "$*" >&2
    exit 1
}

if [ "$#" -ne 2 ]; then
    printf 'Usage: %s SnipTouch.app public-source-directory\n' "$0" >&2
    exit 2
fi

app=$(CDPATH='' cd -P -- "$1" && pwd -P) || fail "Cannot open app directory"
src=$(CDPATH='' cd -P -- "$2" && pwd -P) || fail "Cannot open source directory"
plist="$app/Contents/Info.plist"
source_plist="$src/Resources/Info.plist"
[ -f "$plist" ] && [ -f "$source_plist" ] || fail "Missing Info.plist"
for required in Sources/SnipTouch/SnipTouch.m Sources/SnipTouch/TargetMonitor.m \
    Sources/SnipTouch/TargetMonitor.h Sources/SnipTouch/FirstRun.h Sources/SnipTouch/GestureGate.h \
    Sources/SnipTouch/FirstRun.m Sources/SnipTouch/Target.m \
    Sources/SnipTouch/Target.h Tests/TargetMonitorTests.m Tools/Impact.c Tools/GestureBench.c \
    Tools/status.sh Resources/SnipTouch.png docs/RELEASE.md docs/PERFORMANCE.md; do
    [ -s "$src/$required" ] || fail "Missing $required in the source export"
done

# Check names before recursive searches. This app ships no symlinked frameworks.
account=$(id -un)
unwanted=$(find "$src" "$app" -mindepth 1 \( \
    ! -type d ! -type f -o -iname "*$account*" -o \
    -iname '.env*' -o -iname '.netrc' -o -iname '.npmrc' -o -iname 'credentials*' -o \
    -iname 'id_rsa*' -o -iname 'id_ed25519*' -o -iname 'id_ecdsa*' -o -iname 'secrets*' -o \
    -iname '*.key' -o -iname '*.pem' -o -iname '*.p8' -o -iname '*.p12' -o -iname '*.pfx' -o \
    -iname '*.keychain*' -o -iname '*.mobileprovision' -o -iname '*.provisionprofile' -o \
    -iname '.git' -o -iname '.DS_Store' -o -iname 'build' -o -iname 'dist' -o -iname 'DerivedData' -o \
    -iname '*.dSYM' -o -iname '*.xcarchive' -o -iname '*.app' -o -iname '*.log' -o \
    -iname '*.o' -o -iname '*.a' -o -iname '*.dylib' -o -iname '*.dmg' -o \
    -iname '*.pkg' -o -iname '*.zip' -o -iname 'Snipaste' -o -iname 'Snipaste.exe' \
    \) -print) || fail "Cannot enumerate release files"
[ -z "$unwanted" ] || fail "Unexpected release files:
$unwanted"

# Reject extra binaries even when renamed or missing a filename extension.
binary="$app/Contents/MacOS/SnipTouch"
[ -f "$binary" ] && [ -x "$binary" ] || fail "Missing executable: $binary"
formats=$(find "$src" "$app" -type f ! -path '*/Contents/MacOS/SnipTouch' \
    -exec file {} +) || fail "Cannot identify release files"
if printf '%s\n' "$formats" | grep -E ':[[:space:]]+(Mach-O|ELF|PE32)'; then
    fail "Unexpected compiled binary in the release"
fi

# Keep pattern matches out of this script's own source. Print paths only.
private='[/]Users/[[:alnum:]_.-]+/|CGEventCopy(IOHID)Event|IOHIDEventGet(Sender)ID'
private="$private|BEGIN ([A-Z0-9]+ )?PRIVATE KEY"
scan() {
    for mode in -F -E; do
        pattern=$account
        if [ "$mode" = -E ]; then pattern=$private; fi
        if grep -al "$mode" -e "$pattern" "$@"; then
            fail "Local account, home path, private symbol or private key detected"
        else
            [ "$?" -eq 1 ] || fail "Could not scan release files"
        fi
    done
}
scan -r --include='*.m' --include='*.mm' --include='*.c' --include='*.h' \
    --include='*.cpp' --include='*.hpp' --include='*.swift' --include='*.sh' \
    --include='*.plist' --include='*.plist.in' --include='*.entitlements' \
    --include='*.md' --include='*.txt' --include='*.json' --include='*.yml' --include='*.yaml' "$src"

# Normalize both property lists so XML and binary encodings compare equally.
source_xml=$(plutil -convert xml1 -o - "$source_plist") || fail "Invalid source Info.plist"
bundle_xml=$(plutil -convert xml1 -o - "$plist") || fail "Invalid app Info.plist"
[ "$source_xml" = "$bundle_xml" ] || fail "App and source Info.plist differ"
value() {
    plutil -extract "$1" raw -o - "$plist"
}
[ "$(value CFBundleIdentifier)" = org.sniptouch.SnipTouch ] || fail "Wrong bundle identifier"
[ "$(value LSMinimumSystemVersion)" = 13.0 ] || fail "Wrong minimum macOS version"
[ "$(value CFBundleExecutable)" = SnipTouch ] || fail "Wrong app executable"
icon=$(value CFBundleIconFile) || fail "Missing CFBundleIconFile"
case "$icon" in
    ''|*/*) fail "Invalid icon filename" ;;
    *.icns) ;;
    *) icon="$icon.icns" ;;
esac
icon_path="$app/Contents/Resources/$icon"
[ -f "$icon_path" ] && [ -s "$icon_path" ] || fail "Missing or empty app icon: $icon"

scan "$binary"
for arch in arm64 x86_64; do
    lipo "$binary" -verify_arch "$arch" || fail "Missing $arch executable slice"
done
codesign --verify --strict --verbose=2 "$app" || fail "Invalid app signature"
printf '%s\n' 'Release checks passed for the app and source export.'
