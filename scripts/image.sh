#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
case "${1:-preview}" in
    release) suffix= ;;
    preview) suffix=-local-test ;;
    *) exit 2 ;;
esac
image="$PWD/dist/Mongil-Launcher-$version$suffix.dmg"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/stage"
ditto 'dist/Mongil Launcher.app' "$work/stage/Mongil Launcher.app"
codesign --verify --strict "$work/stage/Mongil Launcher.app"
ln -s /Applications "$work/stage/Applications"
hdiutil create -volname 'Mongil Launcher' -srcfolder "$work/stage" -fs HFS+ -format UDZO "$work/build.dmg"
hdiutil verify "$work/build.dmg"
[[ ! -L "$image" && ! -d "$image" ]] || exit 1
mv -f "$work/build.dmg" "$image"
