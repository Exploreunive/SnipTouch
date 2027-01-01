#!/bin/sh
set -eu
cd "$(dirname "$0")"
umask 077
mkdir -p build
if command -v shellcheck >/dev/null 2>&1; then shellcheck ./build.sh ./audit.sh ./packaging/*.sh; fi
xcrun clang --analyze -Xanalyzer -analyzer-output=text -fobjc-arc -fblocks -Wall -Werror SnipTouch.m
xcrun clang --analyze -Xanalyzer -analyzer-output=text -Wall -Werror Impact.c
sanitized() {
    xcrun clang -O1 -Wall -Wextra -Werror -g -fsanitize=address,undefined \
        -fno-sanitize-recover=all -fno-omit-frame-pointer "$@"
}
for suite in Regression GateTests PresetTests StressTests; do
    sanitized -std=c11 "$suite.c" -o "build/$suite-san"
    "build/$suite-san"
done
for suite in LifecycleTests RoutingTests CommandTests InterceptTests PressTests GestureModeTests FirstRunTests; do
    sanitized -Wno-unused-parameter -fobjc-arc -fblocks "$suite.m" -framework Cocoa -framework Security \
        -framework ApplicationServices -framework ServiceManagement -o "build/$suite-san"
    "build/$suite-san"
done
