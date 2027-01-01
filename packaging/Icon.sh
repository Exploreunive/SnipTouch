#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
dest="${1:?provide the destination .icns path}"
setdir=build/SnipTouch.iconset
mkdir -p "$setdir"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Resources/SnipTouch.png --out "$setdir/icon_${size}x${size}.png" >/dev/null
    n=$((size*2))
    sips -z "$n" "$n" Resources/SnipTouch.png --out "$setdir/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns -o "$dest" "$setdir"
test -s "$dest"
