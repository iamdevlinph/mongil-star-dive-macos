#!/bin/bash
# Shared by the two interactive signing helpers. Keep the updater's public key at repository scope.
repo=iamdevlinph/mongil-star-dive-macos
export GH_HOST=github.com
[[ $(gh api user --jq .login) == iamdevlinph ]] || { echo 'Sign in to GitHub CLI as the project owner.' >&2; exit 1; }
target=$(gh api "repos/$repo" --jq 'select(.permissions.admin and .id == 1514564501) | .visibility')
case "$target" in
    private) echo "Using repository secrets for $repo." ;;
    public)  echo "Using the macos-release environment in $repo." ;;
    *) echo 'Check the original repository and administrator access.' >&2; exit 1 ;;
esac

signing_secret() {
    if [[ $target == public ]]; then
        gh secret "$@" --repo "$repo" --env macos-release
    else
        gh secret "$@" --repo "$repo"
    fi
}
