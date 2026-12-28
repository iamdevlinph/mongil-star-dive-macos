#!/bin/bash
# Run locally on the maintainer's Mac. No credentials go into the checkout.
set +x
set -euo pipefail
umask 077
export GH_HOST=github.com
[[ $(uname -s) == Darwin && -t 0 ]] || { echo 'Run this from an interactive macOS Terminal.' >&2; exit 1; }
command -v gh >/dev/null || { echo 'Install GitHub CLI and run gh auth login first.' >&2; exit 1; }
gh auth status -h github.com >/dev/null 2>&1 || { echo 'Run gh auth login -h github.com first.' >&2; exit 1; }
source "$(dirname "$0")/signing-target.sh"
keys=(APPLE_CERTIFICATE_BASE64 APPLE_CERTIFICATE_PASSWORD APPLE_TEAM_ID APPLE_ID APPLE_APP_SPECIFIC_PASSWORD)
existing=$(signing_secret list --json name --jq '.[].name')
echo "GitHub Actions signing for $repo"
missing=0
for k in "${keys[@]}"; do
    if grep -Fqx "$k" <<<"$existing"; then echo "Configured  $k"; else echo "Missing     $k"; missing=1; fi
done
if [[ ${1:-} == --check ]]; then exit "$missing"; fi
if [[ $missing == 0 && ${1:-} != --replace ]]; then
    echo 'All five names are present. Use --replace only to rotate credentials.'
    exit 0
fi
echo 'This updates all five Apple signing secrets. No release is started.'
echo 'Use a password-protected Developer ID Application .p12 containing its private key.'
echo 'Never enter your Apple Account password. Use an app-specific password.'
read -r -p 'Continue? [y/N] ' reply
[[ "$reply" == y || "$reply" == Y ]] || exit 0
p12=$(/usr/bin/osascript -e 'POSIX path of (choose file with prompt "Select the exported Developer ID Application .p12")')
[[ -f "$p12" && ! -L "$p12" && -s "$p12" && "$p12" == *.p12 ]] || { echo 'No suitable .p12 selected.' >&2; exit 1; }
read -r -s -p 'Certificate export password: ' certpass
echo
[[ -n "$certpass" ]] || exit 1
summary=$(printf '%s\n' "$certpass" | /usr/bin/openssl pkcs12 -in "$p12" -clcerts -nokeys -passin stdin | /usr/bin/openssl x509 -noout -subject -nameopt RFC2253)
team=$(printf '%s\n' "$summary" | sed -nE 's/.*Developer ID Application:.*\(([A-Z0-9]{10})\).*/\1/p')
[[ "$team" =~ ^[A-Z0-9]{10}$ ]] || { echo 'Expected a Developer ID Application certificate.' >&2; exit 1; }
echo "Signing team $team"
read -r -p 'Apple Account email: ' account
read -r -s -p 'App-specific password: ' apppass
echo
[[ "$account" == *@* && -n "$apppass" ]] || exit 1
/usr/bin/base64 -i "$p12" | tr -d '\r\n' | signing_secret set APPLE_CERTIFICATE_BASE64
printf '%s' "$certpass" | signing_secret set APPLE_CERTIFICATE_PASSWORD
unset certpass
printf '%s' "$team"     | signing_secret set APPLE_TEAM_ID
printf '%s' "$account"  | signing_secret set APPLE_ID
printf '%s' "$apppass"  | signing_secret set APPLE_APP_SPECIFIC_PASSWORD
unset apppass
echo 'Configuration saved. The signing job will validate the identity and Apple credentials.'
