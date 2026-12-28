#!/bin/bash
# Only the owner's main-branch release workflow can upload a signed build.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=iamdevlinph/mongil-star-dive-macos
[[ ${GITHUB_REPOSITORY:-} == "$repo" && ${GITHUB_REF:-} == refs/heads/main &&
   ${GITHUB_ACTOR:-} == iamdevlinph && ${GITHUB_TRIGGERING_ACTOR:-} == iamdevlinph &&
   ( ${GITHUB_EVENT_NAME:-} == push || ${GITHUB_EVENT_NAME:-} == workflow_dispatch ) &&
   ${RUNNER_ENVIRONMENT:-} == github-hosted && ${GITHUB_ACTIONS:-} == true && ${GITHUB_SHA:-} == "$(git rev-parse HEAD)" ]] || exit 1
version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
tag="v$version"
image="Mongil-Launcher-$version.dmg"
archive="Mongil-Launcher-$version.zip"
[[ -s "docs/$tag.md" ]] || exit 1
export GH_HOST=github.com
guard_target() {
    [[ $(gh api "repos/$repo" --jq .id) == 1514564501 ]] || { echo 'Expected the original repository.' >&2; exit 1; }
    [[ $(gh api "repos/$repo/git/ref/heads/main" --jq .object.sha) == "$GITHUB_SHA" ]] ||
        { echo 'Main has moved. Review the new commit before releasing.' >&2; exit 1; }
}
guard_target
refs=$(gh api "repos/$repo/git/matching-refs/tags/$tag" --jq '.[].ref')
releases=$(gh api --paginate "repos/$repo/releases?per_page=100" --jq '.[].tag_name')
if grep -Fxq "refs/tags/$tag" <<<"$refs" || grep -Fxq "$tag" <<<"$releases"; then
    echo 'A tag, draft or release already exists for this version. Inspect it first.' >&2
    exit 1
fi
if [[ ${1:-} == --check ]]; then echo "Ready to build $tag at $GITHUB_SHA."; exit 0; fi
[[ ${1:-} == --publish ]] || exit 2
for file in "$image" "$archive" appcast.xml; do
    [[ -s "dist/$file" && ! -L "dist/$file" ]] || exit 1
    grep -Fq "  $file" dist/SHA256SUMS || exit 1
done
(cd dist && shasum -a 256 -c SHA256SUMS)
xcrun stapler validate "dist/$image"
spctl --assess --type open --context context:primary-signature --verbose=4 "dist/$image"
gh release create "$tag" --draft -R "$repo" --target "$GITHUB_SHA" --title "Mongil Launcher $tag" \
    --notes-file "docs/$tag.md" "dist/$image" "dist/$archive" dist/appcast.xml dist/SHA256SUMS
# Keep the release in draft until all uploaded assets match the verified local files.
draft=$(gh api "repos/$repo/releases?per_page=100" --jq ".[] | select(.draft and .tag_name == \"$tag\" and .target_commitish == \"$GITHUB_SHA\") | .id")
[[ $draft =~ ^[0-9]+$ ]] || exit 1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for file in "$image" "$archive" appcast.xml SHA256SUMS; do
    asset=$(gh api "repos/$repo/releases/$draft/assets" --jq ".[] | select(.name == \"$file\" and .state == \"uploaded\") | .id")
    [[ $asset =~ ^[0-9]+$ ]] || exit 1
    gh api -H 'Accept: application/octet-stream' "repos/$repo/releases/assets/$asset" > "$work/$file"
    cmp "dist/$file" "$work/$file"
done
guard_target
gh api -X PATCH "repos/$repo/releases/$draft" -F draft=false --jq .html_url
[[ $(gh api "repos/$repo/releases/tags/$tag" --jq .draft) == false ]]
[[ $(gh api "repos/$repo/commits/$tag" --jq .sha) == "$GITHUB_SHA" ]]
