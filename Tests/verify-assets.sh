#!/bin/bash
# Verify the exact release files with the original public key. Never pass a GitHub token here.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $RUNNER_ENVIRONMENT == github-hosted && $GITHUB_REPOSITORY == iamdevlinph/mongil-star-dive-macos ]]
unset GH_TOKEN GITHUB_TOKEN
mode=$1
version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && -n "$SPARKLE_PUBLIC_KEY" ]]
image=Mongil-Launcher-$version.dmg
zip=Mongil-Launcher-$version.zip
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
releases=https://github.com/iamdevlinph/mongil-star-dive-macos/releases

get_asset() {
    curl -q --proto '=https' --proto-redir '=https' -fsSL --retry 2 --max-time 90 \
        --max-filesize 100000000 "$releases/$1/$2" -o "$work/$2"
}

fetch_release() {
    get_asset latest/download appcast.xml &&
    get_asset latest/download SHA256SUMS &&
    get_asset "download/v$version" "$image" &&
    get_asset "download/v$version" "$zip" &&
    (cd "$work" && shasum -a 256 "$image" "$zip" appcast.xml | cmp - SHA256SUMS)
}

case "$mode" in
    staged) cp "dist/$image" "dist/$zip" dist/appcast.xml dist/SHA256SUMS "$work/" ;;
    public)
        # GitHub's latest link can take a moment to switch after a release or visibility change.
        for attempt in 1 2 3 4 5; do
            if fetch_release; then break; fi
            if [[ $attempt == 5 ]]; then exit 1; fi
            sleep 15
        done
        ;;
    *) exit 2 ;;
esac
(cd "$work" && shasum -a 256 "$image" "$zip" appcast.xml | cmp - SHA256SUMS)
# Only extract bytes authenticated by the maintainer's existing public key.
xcrun swift Tests/VerifyArchive.swift "$work/appcast.xml" "$work/$zip"
ditto -x -k "$work/$zip" "$work"
app="$work/Mongil Launcher.app"
plist="$app/Contents/Info.plist"
codesign --verify --strict --deep "$app"
[[ $(plutil -extract CFBundleIdentifier raw "$plist") == ph.devlin.MongilLauncher ]]
[[ $(plutil -extract CFBundleVersion raw "$plist") == "$version" ]]
[[ $(plutil -extract SUPublicEDKey raw "$plist") == "$SPARKLE_PUBLIC_KEY" ]]
[[ $(plutil -extract SUFeedURL raw "$plist") == "$releases/latest/download/appcast.xml" ]]
for flag in SURequireSignedFeed SURequireFeedBundleIdentifier SUVerifyUpdateBeforeExtraction; do
    [[ $(plutil -extract "$flag" raw "$plist") == true ]]
done
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=4 "$app"
team=$(codesign -dvvv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')
[[ $team =~ ^[A-Z0-9]{10}$ ]]
codesign --verify --strict -R="anchor apple generic and certificate leaf[subject.OU] = \"$team\"" "$work/$image"
xcrun stapler validate "$work/$image"
spctl --assess --type open --context context:primary-signature --verbose=4 "$work/$image"
bash scripts/smoke.sh "$work/$image" release "$app"
bash Tests/live-feed.sh "$mode" "$work"
