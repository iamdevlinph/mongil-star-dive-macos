#!/bin/bash
# Run after build.sh. On your Mac use a Keychain notarytool profile.
# On a disposable GitHub-hosted macOS runner import one Developer ID into a temporary keychain.
set +x
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
fail() { echo "$*" >&2; exit 1; }
[[ $(uname -s) == Darwin ]] || fail 'Use macOS with Xcode.'
version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Invalid VERSION.'
app="$PWD/dist/Mongil Launcher.app"
image="$PWD/dist/Mongil-Launcher-$version.dmg"
[[ ! -L "$app" && $(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist") == ph.devlin.MongilLauncher &&
    $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]] || fail 'Rebuild the launcher first.'
codesign --verify --strict --deep "$app"
work=$(mktemp -d)
kc="$work/signing.keychain-db"
restore=0
clean() {
    local result=$?
    trap - EXIT
    set +e
    if [[ $restore == 1 ]]; then
        security list-keychains -d user -s "${prior[@]}" || result=1
    fi
    if [[ -f "$kc" ]]; then security delete-keychain "$kc" || result=1; fi
    rm -rf "$work"
    exit "$result"
}
trap clean EXIT
trap 'exit 130' INT TERM
case "${1:-local}" in
    ci)
        [[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted && ${GITHUB_REPOSITORY:-} == iamdevlinph/mongil-star-dive-macos && ${GITHUB_REF:-} == refs/heads/main ]] || fail 'Expected the original repository main branch on a GitHub-hosted runner.'
        for name in APPLE_CERTIFICATE_BASE64 APPLE_CERTIFICATE_PASSWORD APPLE_ID APPLE_TEAM_ID APPLE_APP_SPECIFIC_PASSWORD; do
            [[ -n "${!name:-}" ]] || fail "Missing $name. Run scripts/configure-signing.sh from your Mac."
        done
        [[ $APPLE_TEAM_ID =~ ^[A-Z0-9]{10}$ ]] || fail 'Invalid team ID.'
        prior=()
        while IFS= read -r entry; do
            [[ -n $entry ]] && prior+=("$entry")
        done < <(security list-keychains -d user | sed -E 's/^[[:space:]]*"//;s/"[[:space:]]*$//')
        [[ ${#prior[@]} -gt 0 ]] || fail 'Could not read the current keychain list.'
        key=$(openssl rand -hex 32)
        security create-keychain -p "$key" "$kc"
        security set-keychain-settings -lut 14400 "$kc"
        security unlock-keychain -p "$key" "$kc"
        restore=1
        security list-keychains -d user -s "$kc" "${prior[@]}"
        printf '%s' "$APPLE_CERTIFICATE_BASE64" | /usr/bin/base64 -D >"$work/id.p12"
        security import "$work/id.p12" -f pkcs12 -k "$kc" -T /usr/bin/codesign -P "$APPLE_CERTIFICATE_PASSWORD"
        rm -f "$work/id.p12"
        unset APPLE_CERTIFICATE_BASE64 APPLE_CERTIFICATE_PASSWORD
        security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$key" "$kc" >/dev/null
        unset key
        identities=$(security find-identity -v -p codesigning "$kc")
        auth=(--apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" --password "$APPLE_APP_SPECIFIC_PASSWORD")
        unset APPLE_ID APPLE_APP_SPECIFIC_PASSWORD
        ;;
    local)
        [[ -n "${NOTARY_PROFILE:-}" ]] || fail 'Set NOTARY_PROFILE to the local notarytool Keychain profile.'
        identities=$(security find-identity -v -p codesigning)
        auth=(--keychain-profile "$NOTARY_PROFILE")
        ;;
    *) fail 'Use local or ci.' ;;
esac
id=$(printf '%s\n' "$identities" | awk -v team="${APPLE_TEAM_ID:-}" '/Developer ID Application:/ && (!team || index($0, "(" team ")")) {print $2}')
[[ $id =~ ^[A-Fa-f0-9]{40}$ ]] || fail 'Expected exactly one valid Developer ID Application identity with a private key. Set APPLE_TEAM_ID if needed.'
sign() {
    codesign --force --sign "$id" --timestamp "$@"
    local path="${!#}" details
    codesign --verify --strict "$path"
    details=$(codesign -dvvv "$path" 2>&1)
    grep -q '^Authority=Developer ID Application:' <<<"$details" || fail 'Wrong signing certificate.'
    grep -q '^Timestamp=' <<<"$details" || fail 'Missing trusted timestamp.'
}
notarize() {
    local receipt="$work/receipt.json" submission status
    xcrun notarytool submit "$1" "${auth[@]}" --wait --timeout 90m --no-progress --output-format json > "$receipt" ||
        fail 'Apple submission did not complete. Check notarytool history before retrying.'
    submission=$(plutil -extract id raw "$receipt")
    status=$(plutil -extract status raw "$receipt")
    echo "Apple submission $submission returned $status"
    if [[ $status != Accepted ]]; then
        xcrun notarytool log "$submission" "${auth[@]}" | plutil -extract issues json -o - - >&2 || true
        fail 'Apple did not accept this submission. No release created.'
    fi
    xcrun stapler staple "$2" || { sleep 20; xcrun stapler staple "$2"; }
    xcrun stapler validate "$2"
    codesign --verify --strict "$2"
}
framework="$app/Contents/Frameworks/Sparkle.framework"
sparkle="$framework/Versions/B"
sign --options runtime "$sparkle/XPCServices/Installer.xpc"
sign --options runtime --preserve-metadata=entitlements "$sparkle/XPCServices/Downloader.xpc"
sign --options runtime "$sparkle/Autoupdate"
sign --options runtime "$sparkle/Updater.app"
sign --options runtime "$framework"
sign --options runtime "$app"
codesign --verify --strict --deep "$app"
ditto -c -k --keepParent "$app" "$work/app.zip"
notarize "$work/app.zip" "$app"
spctl --assess --type execute --verbose=4 "$app"
ditto -c -k --keepParent "$app" "$PWD/dist/Mongil-Launcher-$version.zip"
bash scripts/image.sh release
sign --identifier ph.devlin.MongilLauncher.dmg "$image"
notarize "$image" "$image"
spctl --assess --type open --context context:primary-signature --verbose=4 "$image"
bash scripts/smoke.sh "$image" release
(cd dist && shasum -a 256 "$(basename "$image")" "Mongil-Launcher-$version.zip" > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
echo "Verified $image"
