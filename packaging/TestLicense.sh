#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
# Verify the exact upstream MITNA-1.0 template, except the project copyright.
blob=$(sed 's/^Copyright (c) 2027 Exploreunive and SnipTouch contributors$/Copyright (c) 2026 Learnmore-smart/' LICENSE | git hash-object --stdin)
test "$blob" = 381c6a37744cd805c70c6f4033eb1e1ee6b3d4c4
grep -Fq 'Copyright (c) 2027 Exploreunive and SnipTouch contributors' LICENSE
for doc in README.md README.en.md docs/RELEASE.md; do
    grep -q 'Anthropic' "$doc"
    grep -q 'Claude' "$doc"
    grep -q 'MITNA-1.0' "$doc"
    grep -q 'LICENSE' "$doc"
done
grep -q 'ClaudeBot' robots.txt
grep -q 'LicenseRef-MITNA-1.0' ai.txt
test -s .well-known/tdmrep.json
printf '%s\n' 'MITNA-1.0 grant, exclusions and notices: PASS'
