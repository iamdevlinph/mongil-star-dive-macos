#!/bin/bash
# Local build for the current Mac. Opening a DMG never starts setup or imports data.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -s) == Darwin && $(/usr/sbin/sysctl -n hw.optional.arm64) == 1 ]] || { echo 'Use an Apple silicon Mac.' >&2; exit 1; }
if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo 'Install the Apple developer tools with xcode-select --install, then run this again.' >&2
    exit 1
fi
bash scripts/test.sh
bash scripts/build.sh
version=$(cat VERSION)
case "${1:-test}" in
    test)
        bash scripts/image.sh preview
        image="dist/Mongil-Launcher-$version-local-test.dmg"
        bash scripts/smoke.sh "$image"
        echo 'Ad hoc local build for this Mac only. Use the signed workflow for distribution.'
        ;;
    signed)
        bash scripts/sign.sh local
        image="dist/Mongil-Launcher-$version.dmg"
        ;;
    *) exit 2 ;;
esac
echo 'Drag Mongil Launcher to Applications. Open it and choose Import v0.1.2 for the existing installation.'
open "$image"
