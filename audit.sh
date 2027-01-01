#!/bin/sh
set -eu
cd "$(dirname "$0")"
umask 077
mkdir -p build
if command -v shellcheck >/dev/null 2>&1; then shellcheck ./build.sh ./audit.sh ./Tools/status.sh ./packaging/*.sh; fi
analyze() {
    xcrun clang --analyze -Xanalyzer -analyzer-output=text -ISources/SnipTouch -Wall -Werror "$@"
}
for file in Sources/SnipTouch/*.m; do
    analyze -fobjc-arc -fblocks "$file"
done
analyze Tools/Impact.c
analyze -std=c11 Tools/GestureBench.c
sanitized() {
    xcrun clang -ISources/SnipTouch -O1 -Wall -Wextra -Werror -g -fsanitize=address,undefined \
        -fno-sanitize-recover=all -fno-omit-frame-pointer "$@"
}
for suite in Regression GateTests PresetTests StressTests; do
    sanitized -std=c11 "Tests/$suite.c" -o "build/$suite-san"
    "build/$suite-san"
done
for suite in LifecycleTests RoutingTests CommandTests InterceptTests PressTests GestureModeTests FirstRunTests TargetMonitorTests; do
    sanitized -Wno-unused-parameter -fobjc-arc -fblocks "Tests/$suite.m" \
        Sources/SnipTouch/FirstRun.m Sources/SnipTouch/Target.m Sources/SnipTouch/TargetMonitor.m \
        -framework Cocoa -framework Security \
        -framework ApplicationServices -framework ServiceManagement -o "build/$suite-san"
    "build/$suite-san"
done
