#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$RUNNER_ENVIRONMENT" == github-hosted && "$GITHUB_REPOSITORY" == iamdevlinph/mongil-star-dive-macos ]]
version=$(cat VERSION)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/Mongil Launcher.app"
c="$app/Contents"
mkdir -p "$c/MacOS"
cp "dist/Mongil Launcher.app/Contents/Info.plist" "$c/"
ditto "dist/Mongil Launcher.app/Contents/Frameworks" "$c/Frameworks"
for name in CFBundleVersion CFBundleShortVersionString; do
    plutil -replace "$name" -string '0.0.1' "$c/Info.plist"
done
xcrun swiftc -swift-version 5 -parse-as-library -target arm64-apple-macos15.0 -F "$c/Frameworks" -framework Sparkle \
    -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' Sources/PrivateRelease.swift Tests/LiveFeed.swift \
    -o "$c/MacOS/MongilLauncher"
codesign --force --sign - "$app"
for attempt in 1 2 3; do
    if "$c/MacOS/MongilLauncher" "$version" "$PWD/dist/Mongil-Launcher-$version.zip"; then exit 0; fi
    sleep 5
done
exit 1
