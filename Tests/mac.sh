#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ ${RUNNER_ENVIRONMENT:-} == github-hosted && $(uname) == Darwin && $(uname -m) == arm64 ]] || exit 2
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Use only inert placeholder files in a disposable home. Test real macOS flock, lsof and trash.
home="$work/Disposable Account"
data="$home/Library/Application Support/Mongil Launcher"
mkdir -p "$data/Bottle" "$data/Engine-1936ca18/bin"
printf 'Mongil Mac Test / Phase 1 / 1936ca18\n' > "$data/.mongil-mac-test"
touch "$data/session.lock" "$data/Bottle/system.reg" "$data/Engine-1936ca18/bin/wine"
controller='dist/Mongil Launcher.app/Contents/Resources/Launcher.pl'
HOME="$home" /usr/bin/perl "$controller" --status > "$work/state.json"
[[ $(plutil -extract state raw "$work/state.json") == partial ]]
exec 8<"$data/Bottle/system.reg"
if HOME="$home" /usr/bin/perl "$controller" --trash-data > "$work/busy.txt"; then
    echo 'Busy simulated bottle should have been refused.'
    exit 1
fi
exec 8<&-
grep 'Quit Netmarble' "$work/busy.txt"
[[ -e "$data/Bottle/system.reg" ]]
HOME="$home" /usr/bin/perl "$controller" --trash-data
[[ ! -e "$data" ]]
echo 'macOS protected open files and trashed the idle test installation.'
xcrun swift Tests/open-window.swift "$PWD/dist/Mongil Launcher.app"
