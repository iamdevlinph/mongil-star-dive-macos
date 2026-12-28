#!/bin/bash
# Read-only tests on the packaged bundle, with an empty disposable home for Perl.
set -euo pipefail
cd "$(dirname "$0")/.."
image=$1
work=$(mktemp -d)
cleanup() {
    if [[ -d "$work/mount/Mongil Launcher.app" ]]; then
        hdiutil detach "$work/mount" || return
    fi
    rm -rf "$work"
}
trap cleanup EXIT
mkdir -p "$work/home/Library/Application Support"
hdiutil attach -readonly -nobrowse -mountpoint "$work/mount" "$image"
app="$work/mount/Mongil Launcher.app"
[[ -d "$app" && $(readlink "$work/mount/Applications") == /Applications ]]
codesign --verify --strict --deep --verbose=2 "$app"
if [[ -n "${3:-}" ]]; then
    # The signed ZIP and mounted volume must contain the same application.
    diff -qr "$3/Contents" "$app/Contents"
fi
lipo "$app/Contents/MacOS/MongilLauncher" -verify_arch arm64
r="$app/Contents/Resources"
HOME="$work/home" /usr/bin/perl "$r/Launcher.pl" --status > "$work/state.json"
[[ $(plutil -extract state raw "$work/state.json") == empty ]]
[[ ! -e "$work/home/Library/Application Support/Mongil Launcher" ]]
[[ -s "$r/Sparkle-LICENSE.txt" && -s "$app/Contents/Frameworks/Sparkle.framework/Sparkle" ]]
[[ -s "$r/Icon.icns" && -s "$r/GraphicsCheck.exe" ]]
cmp LICENSE "$r/LICENSE"
cmp THIRD_PARTY.md "$r/THIRD_PARTY.md"
echo 'Mounted app, code signature, arm64 slice, resources and clean startup state verified.'
if [[ "${2:-}" == release ]]; then
    xcrun stapler validate "$app"
    spctl --assess --type execute --verbose=4 "$app"
fi
