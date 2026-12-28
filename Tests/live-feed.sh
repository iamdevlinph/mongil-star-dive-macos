#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$RUNNER_ENVIRONMENT" == github-hosted && "$GITHUB_REPOSITORY" == iamdevlinph/mongil-star-dive-macos ]]
version=$(cat VERSION)
assets=${2:-$PWD/dist}
work=$(mktemp -d)
server=
cleanup() {
    if [[ -n "$server" ]]; then kill "$server" 2>/dev/null || true; fi
    rm -rf "$work"
}
trap cleanup EXIT
unset STAGED_FEED GH_TOKEN GITHUB_TOKEN
case "$1" in
    staged)
        mkdir "$work/feed"
        cp "$assets/appcast.xml" "$work/feed/"
        python3 - "$work" <<'PYTHON' &
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys
work = Path(sys.argv[1])
with ThreadingHTTPServer(("127.0.0.1", 0), partial(SimpleHTTPRequestHandler, directory=str(work/"feed"))) as server:
    (work/"port").write_text(str(server.server_port))
    server.serve_forever()
PYTHON
        server=$!
        for attempt in {1..50}; do
            if [[ -s "$work/port" ]]; then break; fi
            sleep 0.1
        done
        export STAGED_FEED="http://127.0.0.1:$(cat "$work/port")/appcast.xml"
        ;;
    public) ;;
    *) exit 2 ;;
esac
app="$work/Mongil Launcher.app"
c="$app/Contents"
mkdir -p "$c/MacOS"
cp "$assets/Mongil Launcher.app/Contents/Info.plist" "$c/"
ditto "$assets/Mongil Launcher.app/Contents/Frameworks" "$c/Frameworks"
for name in CFBundleVersion CFBundleShortVersionString; do
    plutil -replace "$name" -string '0.0.1' "$c/Info.plist"
done
xcrun swiftc -swift-version 5 -parse-as-library -target arm64-apple-macos15.0 -F "$c/Frameworks" -framework Sparkle \
    -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' Sources/UpdatePolicy.swift Tests/LiveFeed.swift \
    -o "$c/MacOS/MongilLauncher"
codesign --force --sign - "$app"
for attempt in 1 2 3; do
    if "$c/MacOS/MongilLauncher" "$version" "$assets/Mongil-Launcher-$version.zip"; then exit 0; fi
    sleep 5
done
exit 1
