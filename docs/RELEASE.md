# Building a signed private DMG

A local test image, a locally signed image and a signed GitHub release all use the same SwiftUI source. Only the last option publishes a release. The Apple flows send a ZIP of the app and the final disk image to Apple's notarization service. Neither submission contains your Wine profile, game files or credentials.

## Choose a route

| Goal | From the repository root | Result |
| --- | --- | --- |
| Test on this Mac | `bash scripts/local.sh` or double-click Build Local.command | `dist/Mongil-Launcher-0.3.1-local-test.dmg` with an ad hoc signature |
| Sign on this Mac | Set up the Keychain profile below, then `NOTARY_PROFILE=mongil-notary bash scripts/local.sh signed` | `dist/Mongil-Launcher-0.3.1.dmg` and `dist/SHA256SUMS` |
| Release to the private repo | Configure secrets, then start the [signed workflow](https://github.com/iamdevlinph/mongil-star-dive-macos/actions/workflows/release.yml) | A private release with the DMG, Sparkle ZIP, signed appcast and SHA256SUMS |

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

## Private GitHub release

1. Use the private [iamdevlinph/mongil-star-dive-macos](https://github.com/iamdevlinph/mongil-star-dive-macos) checkout. Review release code and restrict repository write access before adding credentials. The workflow is pinned to that repository and main. GitHub Actions must allow the pinned checkout action and the release job's `contents: write` permission.
2. Use GitHub CLI as repository administrator. If needed run `gh auth login -h github.com`. To reuse a Developer ID Application certificate, export the identity including the private key from Keychain Access as a password-protected .p12 **outside the repository**. Keep the export password and app-specific password in your password manager.
3. Run the setup helper from an interactive Mac terminal. It shows missing names, requests confirmation, opens a file picker and prompts locally. It extracts the team ID from the certificate, then sends the five secret values directly to this repository using GitHub CLI. It does not start a release.

```bash
git pull --ff-only
bash scripts/configure-signing.sh
bash scripts/configure-signing.sh --check
```

If all five names already exist, the helper leaves them alone. Use `--replace` only for a deliberate rotation. If only some are present, confirming the setup replaces the entire set. The check validates presence only. The signing job verifies the identity and Apple service credentials.

| Repository Actions secret | Value |
| --- | --- |
| `APPLE_CERTIFICATE_BASE64` | Base64 of the password-protected Developer ID Application .p12, including the private key |
| `APPLE_CERTIFICATE_PASSWORD` | Export password |
| `APPLE_TEAM_ID` | Ten-character Apple developer team ID |
| `APPLE_ID` | Authorized Apple Account email |
| `APPLE_APP_SPECIFIC_PASSWORD` | App-specific password for notarization |

The workflow reads **repository Actions secrets**. Secrets scoped to a different repository or solely to a GitHub environment are unavailable to this workflow. If the picker or OpenSSL cannot read the export, check its password, format and private key. You can also use [repository secret settings](https://github.com/iamdevlinph/mongil-star-dive-macos/settings/secrets/actions). Avoid showing the certificate or its base64 representation in Terminal.

4. Configure Sparkle once from the maintainer Mac. This step is separate from the five Apple settings.

```bash
bash scripts/setup-sparkle.sh
```

The helper verifies the pinned Sparkle distribution, creates a signing key for `ph.devlin.MongilLauncher` in your login Keychain, and configures the **repository variable** `SPARKLE_PUBLIC_KEY` and **Actions secret** `SPARKLE_PRIVATE_KEY`. It leaves an existing pair alone. Keep a separate encrypted backup. An app update requires the same signing key. Never paste the private key into chat or commit it. See [Sparkle signing](https://sparkle-project.org/documentation/) for key management.

5. When ready to sign and publish, run this once. A successful run publishes to the private [Releases page](https://github.com/iamdevlinph/mongil-star-dive-macos/releases).

```bash
gh workflow run release.yml -R iamdevlinph/mongil-star-dive-macos --ref main
gh run list -R iamdevlinph/mongil-star-dive-macos --workflow release.yml --event workflow_dispatch --limit 1
```

Alternatively choose **Actions → Signed private DMG → Run workflow → main**. The release process also recognizes exact main-branch commit subjects `Release v0.3.1` and `Retry release v0.3.1` matched to VERSION. Use one trigger. Ordinary pushes and pull requests do not sign or publish.

6. Check the run and the versioned assets. For a separate integrity check, download the DMG, ZIP, appcast.xml and SHA256SUMS into an empty folder and run the following.

```bash
shasum -a 256 -c SHA256SUMS
codesign --verify --strict --verbose=2 Mongil-Launcher-0.3.1.dmg
xcrun stapler validate Mongil-Launcher-0.3.1.dmg
spctl --assess --type open --context context:primary-signature --verbose=4 Mongil-Launcher-0.3.1.dmg
```

## Sign locally instead

Keep the Developer ID Application private key in the Mac login keychain. Store the Apple service credentials interactively, once. Skip the first command if you have an existing profile and substitute its name on the second line.

```bash
xcrun notarytool store-credentials mongil-notary
NOTARY_PROFILE=mongil-notary bash scripts/local.sh signed
```

If you have multiple signing teams, set `APPLE_TEAM_ID` to select one. This path neither uploads signing credentials to GitHub nor creates a release. The app and image still go to Apple for notarization.

## What the pipeline verifies

1. Linux runs the probe assertions, settings tests, simulated lifecycle and publisher checks. The Mac job compiles with Swift, generates the icon, verifies resources, starts the window and exercises the Trash guard with disposable data.
2. The signing job creates a temporary keychain on the hosted Mac, imports the selected Developer ID, signs the nested Sparkle helpers and framework followed by the app with Hardened Runtime and checks the timestamp. A cleanup trap restores the keychain list and removes temporary credentials.
3. It submits the zipped app, waits for acceptance, staples the ticket, validates it and runs Gatekeeper assessment. It then builds the DMG with an Applications link, signs and notarizes the image, staples and checks it, mounts it read-only and verifies the app again.
4. Sparkle signs the ZIP of the stapled app and the single-release feed. The job checks the upload target, bundle ID, version, ZIP URL and size, release notes and both signatures. It uploads the DMG, ZIP, appcast.xml and SHA256SUMS to a draft. All four assets must match the local files byte for byte before publication.
5. After publication, a temporary older host asks Sparkle to discover the published update using the job's GitHub token. The check also retrieves the ZIP via the GitHub API and compares its bytes. A failure at this final step means the release is already published. Inspect it before taking action. This test never installs the update.

The app uses Sparkle 2.11.0 from its [Swift package](https://github.com/sparkle-project/Sparkle/blob/2.11.0/Package.swift). For each check, the launcher requests the appcast asset from the private GitHub release API. It passes GitHub’s short-lived HTTPS redirect to Sparkle, which validates the signed XML. Only the expected GitHub asset hosts are accepted. If GitHub stops returning that redirect, users can still install the signed DMG through Tools → GitHub Releases. The appcast uses a versioned GitHub download URL. The request delegate checks that exact URL and substitutes the corresponding private API asset ID. External release notes and package installation are disabled. Updates use a separate authenticated session from the Wine installer.

New Apple submissions can take time. If a job times out, check the notarization history before retrying. If upload verification fails, inspect any existing draft. The workflow refuses to overwrite drafts or tags. For a new version update `VERSION`, the version in `Resources/Launcher.pl`, and the matching `docs/vX.Y.Z.md` release notes. Keep published builds immutable.

## Boundaries and release checklist

- On a clean test account, verify installation, login, patching, one battle, quitting, a second launch and uninstall.
- Verify the new app from a downloaded, quarantined copy on a second Mac. Keep macOS security protections intact. Stop on publisher or security warnings.
- The release signature covers the launcher and DMG. The runtime is downloaded separately. Reassess the source, licensing, code signatures, notarization and publisher requirements before bundling or making the project public.
- Keep the repository private for this build. Use GitHub CLI authentication for private Sparkle checks or a signed-in browser for manual DMG downloads. Keep the signed release ZIP and appcast together. No user token is bundled.

Further reading includes [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [custom notarization workflows](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow), [GitHub Actions secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets?tool=cli) and [GitHub CLI releases](https://cli.github.com/manual/gh_release_create).
