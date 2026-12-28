#!/bin/bash
# Use the distribution checksum from Sparkle's tagged Swift package manifest.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
tmp=$(mktemp -d "$PWD/.build/sparkle-XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
url=https://github.com/sparkle-project/Sparkle/releases/download/2.11.0/Sparkle-for-Swift-Package-Manager.zip
checksum=f5328479d1cc4474e22ee872b4bba05f1db736490aedf9edfa50cf07f98a6c15
curl -q --proto '=https' --proto-redir '=https' -fsSL --max-time 180 --retry 3 "$url" -o "$tmp/sparkle.zip"
(cd "$tmp" && echo "$checksum  sparkle.zip" | shasum -a 256 -c -)
ditto -x -k "$tmp/sparkle.zip" "$tmp/sdk"
test -x "$tmp/sdk/bin/sign_update"
test -d "$tmp/sdk/Sparkle.xcframework"
if [[ -d .build/sparkle || -L .build/sparkle ]]; then mv .build/sparkle "$tmp/old"; fi
mv "$tmp/sdk" .build/sparkle
