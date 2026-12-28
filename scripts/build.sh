#!/bin/bash
# Builds only the thin, native companion app. No game or third-party installer in the bundle.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -s) == Darwin ]] || { echo 'Use macOS with Xcode command line tools.' >&2; exit 1; }
version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
grep -Fq "my \$version = '$version';" Resources/Launcher.pl
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/Mongil Launcher.app"
c="$app/Contents"
mkdir -p "$c/Frameworks" "$c/MacOS" "$c/Resources" "$work/Icon.iconset" dist
cat > "$c/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>ph.devlin.MongilLauncher</string>
<key>CFBundleName</key><string>Mongil Launcher</string>
<key>CFBundleDisplayName</key><string>Mongil Launcher</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleExecutable</key><string>MongilLauncher</string>
<key>CFBundleVersion</key><string>$version</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleIconFile</key><string>Icon</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSDownloadsFolderUsageDescription</key><string>Read a Netmarble installer you select if its automatic download fails.</string>
<key>NSHumanReadableCopyright</key><string>Copyright © 2026 Devlin Pajaron. GNU GPL version 3.</string>
<key>SUFeedURL</key><string>https://github.com/iamdevlinph/mongil-star-dive-macos/releases/latest/download/appcast.xml</string>
<key>SUEnableAutomaticChecks</key><false/>
<key>SUAllowsAutomaticUpdates</key><false/>
<key>SUAutomaticallyUpdate</key><false/>
<key>SUEnableSystemProfiling</key><false/>
<key>SUEnableJavaScript</key><false/>
<key>SUAllowsPackageUpdates</key><false/>
<key>SURequireSignedFeed</key><true/>
<key>SURequireFeedBundleIdentifier</key><true/>
<key>SUVerifyUpdateBeforeExtraction</key><true/>
<key>SUAllowsKeyRotationBeforeExtraction</key><false/>
</dict></plist>
PLIST
if [[ -n "${SPARKLE_PUBLIC_KEY:-}" ]]; then
    [[ "$SPARKLE_PUBLIC_KEY" =~ ^[A-Za-z0-9+/]{43}=$ ]] || exit 1
    plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_KEY" "$c/Info.plist"
fi
plutil -lint "$c/Info.plist"
bash scripts/get-sparkle.sh
framework=$(find .build/sparkle/Sparkle.xcframework -type d -name Sparkle.framework -print)
[[ -d "$framework" ]]
ditto "$framework" "$c/Frameworks/Sparkle.framework"
cp .build/sparkle/LICENSE "$c/Resources/Sparkle-LICENSE.txt"
xcrun swift scripts/icon.swift "$work/Icon.iconset"
iconutil --convert icns "$work/Icon.iconset" -o "$c/Resources/Icon.icns"
cp LICENSE THIRD_PARTY.md Resources/Launcher.pl Resources/MongilStorage.pm "$c/Resources/"
/usr/bin/base64 -D -i Probe/GraphicsCheck.b64 -o "$c/Resources/GraphicsCheck.exe"
echo "02c3e40c6a94189b2639f66cc5cefc12f3c9974bea55f32c10cb8a6e44509ffd  $c/Resources/GraphicsCheck.exe" | shasum -a 256 -c -
xcrun swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos15.0 -F "$c/Frameworks" -framework Sparkle \
    -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' Sources/*.swift -o "$c/MacOS/MongilLauncher"
codesign --force --sign - --options runtime "$app"
codesign --verify --strict --verbose=2 "$app"
out='dist/Mongil Launcher.app'
if [[ -e "$out" ]]; then
    [[ -d "$out" && ! -L "$out" && $(plutil -extract CFBundleIdentifier raw "$out/Contents/Info.plist") == ph.devlin.MongilLauncher ]] || exit 1
    mv "$out" "$work/old.app"
fi
mv "$app" "$out"
echo "Built $out (local ad hoc signature)"
