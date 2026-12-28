#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
if [[ $(uname) == Darwin ]]; then
    /usr/bin/base64 -D -i Probe/GraphicsCheck.b64 -o "$work/GraphicsCheck.exe"
else
    base64 --decode Probe/GraphicsCheck.b64 > "$work/GraphicsCheck.exe"
fi
echo "02c3e40c6a94189b2639f66cc5cefc12f3c9974bea55f32c10cb8a6e44509ffd  $work/GraphicsCheck.exe" | shasum -a 256 -c -
cc -std=c11 -Wall -Werror Probe/test-graphics.c -o "$work/test-graphics"
"$work/test-graphics"
echo 'All eight simulated D3D11 paths passed.'
for file in scripts/*.sh; do bash -n "$file"; done
if [[ -f Resources/Launcher.pl ]]; then
    perl -c Resources/Launcher.pl
    PROBE="$work/GraphicsCheck.exe" perl Tests/settings.pl
    if [[ $(uname) == Linux ]]; then
        PROBE="$work/GraphicsCheck.exe" python3 Tests/integration.py -v
    fi
fi
