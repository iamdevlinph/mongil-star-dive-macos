# Building and releasing Mongil Launcher

A local test image, a locally signed image and a signed GitHub release all use the same SwiftUI source. Only the last option publishes a release. The Apple flows send a ZIP of the app and the final disk image to Apple's notarization service. Neither submission contains your Wine profile, game files or credentials.

## Choose a route

| Goal | From the repository root | Result |
| --- | --- | --- |
| Test on this Mac | `bash scripts/local.sh` or double-click Build Local.command | `dist/Mongil-Launcher-0.4.0-local-test.dmg` with an ad hoc signature |
| Sign on this Mac | Set up the Keychain profile below, then `NOTARY_PROFILE=mongil-notary bash scripts/local.sh signed` | `dist/Mongil-Launcher-0.4.0.dmg` and `dist/SHA256SUMS` |
| Release via GitHub Actions | Configure secrets, then start the [signed workflow](https://github.com/iamdevlinph/mongil-star-dive-macos/actions/workflows/release.yml) | A release with the DMG, Sparkle ZIP, signed appcast and SHA256SUMS |

## Requirements for Apple signing

- Active [Apple Developer Program](https://developer.apple.com/programs/) membership with access to a [Developer ID Application certificate](https://developer.apple.com/developer-id/) and its private key. An existing valid Developer ID Application identity can be reused. Apple Development, Apple Distribution and Developer ID Installer serve other purposes.
- A signing team ID and an Apple Account authorized for that team. For this workflow, use two-factor authentication and an [app-specific password](https://support.apple.com/en-us/102654). Keep the primary Apple Account password out of all scripts and GitHub.
- Current Xcode with the active developer directory and license set up for local notarization, or GitHub's hosted macOS runner. The bundle ID is `ph.devlin.MongilLauncher`. The image is signed as `ph.devlin.MongilLauncher.dmg`. The GitHub release also requires a separate Sparkle signing key for this launcher.

You can check the local identity and tools without changing credentials.

```bash
security find-identity -v -p codesigning
xcrun --find swiftc
xcrun --find notarytool
xcrun --find stapler
```

The first command should list a valid Developer ID Application identity. If it is missing, look in Keychain Access → My Certificates and confirm the certificate expands to show its private key. Never post the key, .p12 file, passwords, private keychain or secret values in an issue or chat.

## GitHub signing configuration

The release workflow accepts pushes and manual runs by the owner on `main` in the original repository. Pull requests run read-only CI without signing secrets. Keep write access restricted and review workflows, scripts and dependencies before merging. The repository needs to allow the pinned checkout action and the release job's `contents: write` permission.

### When changing visibility

1. Confirm the signed release is the latest stable version. Check repository history, old Actions logs, screenshots, tags, drafts and earlier releases before changing visibility. The DMG is the upgrade path from private builds. The new feed needs public downloads.
2. Once public, check [Verify public downloads](https://github.com/iamdevlinph/mongil-star-dive-macos/actions/workflows/public.yml). The workflow listens for the GitHub `public` event and can also run manually on main. Allow time for the download links to propagate. Resolve failures before announcing the release. Keep the latest release, its source tag, feed and ZIP accessible.
3. Protect `main` against force pushes and deletion. Require the **tests** and **mac** checks for pull requests. Review Actions permissions and require approval of workflows from external contributors. Restrict who can push to the screenshots branch.
4. Create the [macos-release environment](https://github.com/iamdevlinph/mongil-star-dive-macos/settings/environments) and allow deployments from the `main` branch only. Use the signing helpers below on the original signing Mac to populate the environment from your existing certificate and Sparkle key. Confirm the six names under the environment, then remove the duplicate repository-level secrets once the backups and environment are verified. A repository-level secret remains available outside the environment until removed. Keep the public key as a repository variable.
5. Before promoting a build for general use, complete the [manual tests](#manual-tests) and resolve any platform or publisher concerns.

### Credentials

Use GitHub CLI as the owner. Export the Developer ID Application identity including its private key as a password-protected .p12 outside the checkout. The helper checks the repository ID and administrator access. It targets repository secrets while private and the **macos-release** environment once public. It never transfers existing secrets from GitHub.

```bash
git pull --ff-only
bash scripts/configure-signing.sh
bash scripts/configure-signing.sh --check
bash scripts/setup-sparkle.sh
```

The Apple helper checks the five names first. Confirming the prompt with a partial set replaces all five values. Use `--replace` only for a deliberate rotation. The presence check cannot validate the certificate or Apple account. The signing job verifies those.

| Setting | Value |
| --- | --- |
| `APPLE_CERTIFICATE_BASE64` | Base64 of the password-protected Developer ID Application .p12 with private key |
| `APPLE_CERTIFICATE_PASSWORD` | Export password |
| `APPLE_TEAM_ID` | Ten-character Apple developer team ID |
| `APPLE_ID` | Authorized Apple Account email |
| `APPLE_APP_SPECIFIC_PASSWORD` | App-specific password for notarization |
| `SPARKLE_PRIVATE_KEY` | Signing seed from the existing Keychain entry, exported by the helper |
| `SPARKLE_PUBLIC_KEY` | Public repository variable, shared by the launcher and release checks |

Keep the original Sparkle key for `ph.devlin.MongilLauncher` in the login Keychain with an encrypted backup. The setup helper checks the downloaded Sparkle tools and compares the local public key to the existing variable before exporting. If they differ, restore the original key. Do not generate a replacement to fix access. Never put secrets, key files, credentials or Keychain exports in commits, logs or issues.

## Release a new version

Update `VERSION`, the version in `Resources/Launcher.pl` and `docs/vX.Y.Z.md`. Keep the bundle ID, public key and installation root stable. Use **one** trigger. Either use the exact main-branch commit subject `Release vX.Y.Z` with the new version, or run **Actions → Signed macOS release → Run workflow → main** once the checks pass. The command-line equivalent is below.

```bash
gh workflow run release.yml -R iamdevlinph/mongil-star-dive-macos --ref main
gh run list -R iamdevlinph/mongil-star-dive-macos --workflow release.yml --limit 1
```

If Apple takes longer than the job timeout, check notarization history first. Inspect an existing draft or tag before retrying. A rerun or a `Retry release vX.Y.Z` commit must target the current main commit. The publisher refuses to overwrite any tag, draft or published release. Use a new version for a correction after publication.

### Verification

1. Linux runs the simulation suite and publisher rejection cases. macOS compiles the app, checks the native window and tests file-in-use and Trash behavior with disposable data.
2. A GitHub-hosted Mac signs the nested Sparkle helpers, framework and app with hardened runtime in a temporary keychain. Apple notarizes the zipped app and signed DMG separately. The job staples tickets and checks Gatekeeper.
3. Sparkle signs the ZIP of the stapled app and the single-item appcast. The build checks the feed signature, bundle identity, version, notes, ZIP size and versioned URL. A second check uses the public key to verify the ZIP before extraction. It compares the app with the mounted disk image and tests real Sparkle discovery in a disposable older host via a loopback feed.
4. The publisher downloads all four draft assets and requires an exact byte match. It rechecks main before publishing and verifies the resulting tag. The corresponding source is available from the same tag, including `Probe/graphics-check.c`, `Probe/build-probe.sh`, and build scripts.
5. The public job fetches the latest appcast and SHA256SUMS plus versioned DMG and ZIP without a GitHub login. It repeats the asset checks and uses Sparkle's real public feed URL. This check runs after publication. If it fails, investigate the existing release before retrying. No test installs an update into a player's application.

### Refreshing the approved Netmarble installer

Run **Actions → Check upstream installers** on the owner's main branch. On Windows require a valid Authenticode chain and the expected Netmarble Corporation publisher. Inspect the signer and compare both SHA-256 results, ignoring hex case. The Mac job uses the launcher's own download and format checks. Neither job starts the installer. Review changes before updating `$installer_sha` in `Resources/Launcher.pl` and shipping a new signed launcher. Never approve a file based only on its filename, a user's cached copy or the presence of a certificate table.

The Mac audit also reports Wine code signatures and Gatekeeper assessments. Review those results even when the workflow succeeds. The pinned Wine archive includes unsigned native code. The launcher and DMG tickets cannot certify that runtime. Revisit [Apple's network installer guidance](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow/) and third-party licenses before distributing a runtime.

## Manual tests

- Download using a browser on a clean Apple silicon account without GitHub CLI. Leave quarantine and all security protections in place. Verify setup progress, interruption and retry. Stop on any system or game warning.
- Test sign-in, patching, a battle, quitting both programs and reopening Netmarble. Do not upload account screenshots or private logs.
- Exercise a real Sparkle replacement from an older public-feed build when a newer release is available. Confirm the game profile and saves survive and the launcher waits for active sessions to end.
- Use a disposable profile to check both uninstall choices and verify unrelated profiles remain intact.

## Sign locally instead

Keep the Developer ID Application private key in the Mac login keychain. Store the Apple service credentials interactively, once. Skip the first command if you have an existing profile and substitute its name on the second line.

```bash
xcrun notarytool store-credentials mongil-notary
NOTARY_PROFILE=mongil-notary bash scripts/local.sh signed
```

If you have multiple signing teams, set `APPLE_TEAM_ID` to select one. This path neither uploads signing credentials to GitHub nor creates a release. The app and image still go to Apple for notarization.

Further reading includes [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [custom notarization workflows](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow), [GitHub Actions secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets?tool=cli) and [GitHub CLI releases](https://cli.github.com/manual/gh_release_create).
