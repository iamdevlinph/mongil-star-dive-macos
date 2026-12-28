# Mongil Launcher for Mac

A private, unofficial Apple silicon companion for **MONGIL: STAR DIVE**. It prepares a separate Windows profile and opens the official Netmarble launcher for sign-in, patching and play. Version 0.2.0 uses a native SwiftUI window and preserves the runtime choices from the working v0.1.2 Mac test.

[Private releases](https://github.com/iamdevlinph/mongil-star-dive-macos/releases) · [Build and sign](docs/RELEASE.md) · [Test results](https://github.com/iamdevlinph/mongil-star-dive-macos/actions/workflows/ci.yml) · [Official PC page](https://stardive.netmarble.com/en/pcplay)

## Already playing with v0.1.2?

Use **Import v0.1.2**. Leave the existing installation intact until you have built or downloaded the new app. No extra DirectX package, Wine installation, VC++ reinstall or separate requirements checker is needed for the profile that already played successfully.

1. Install the Mac app from a signed private release when available, or [build a local copy](#build-a-local-copy). Drag **Mongil Launcher.app** to Applications, then eject the image.
2. Back up any important local saves. Quit the game, exit Netmarble from its tray or menu, and close the v0.1.2 test. If its Terminal window is waiting for a result, press Return.
3. Open the Mac app and click **Import v0.1.2**. Choose `~/Downloads/Mongil-Mac-v0.1.2`, the folder with `Support` and `Mongil Data`. The data folder itself is also accepted when the original Support folder sits beside it.
4. Review the source and destination, then click **Move Installation**. The launcher checks the v0.1.2 script fingerprint, folder marker, layout, ownership, lock, open engine files and volume. It moves the entire data directory on the same disk, adjusts known private Wine home links and leaves the old scripts behind. Import starts no installers.
5. Choose **Open Netmarble**, sign in there if asked, and launch MONGIL. The short teal window is the DirectX 11 check. If Netmarble proposes a full download, cancel and check the existing STARDIVE directory first. Publisher updates may still download patches.
6. Play a battle, exit the game and Netmarble, then launch a second time. Keep the original kit until this works. Do not run its .command files after import, since the old launcher can create a second installation.

The import requires your own trusted, unmodified kit on the same volume. It refuses to merge two installations. The v0.1.2 fingerprint identifies the original setup script. It cannot attest to every binary or edit inside an existing installation.

## Build a local copy

For a local test you need Apple silicon, macOS 15+, Apple command line developer tools and a checkout of this private repository. If `xcrun --find swiftc` fails, install the tools with `xcode-select --install`. Use an authenticated GitHub CLI to clone once.

```bash
gh repo clone iamdevlinph/mongil-star-dive-macos
cd mongil-star-dive-macos
bash scripts/local.sh
```

If you already cloned the project, run these commands inside the existing checkout.

```bash
git pull --ff-only
bash scripts/local.sh
```

You can also double-click **Build Local.command** in the checkout. It runs tests, compiles the app, creates and verifies a local test DMG, then opens the image. The build never changes the game folder. The ad hoc signature is for testing on the build Mac. [Developer ID signing and notarization](docs/RELEASE.md) are separate, with both local and private GitHub options.

## Requirements

| Component | What you need |
| --- | --- |
| Mac | Apple silicon and macOS 15 or newer. The reference play session used an M3 Pro on macOS 15.8.6. Intel Macs and future macOS compatibility are unverified. |
| Rosetta | Required for the Intel Wine engine. The native Mac launcher runs as arm64. To check, run `/usr/bin/arch -x86_64 /usr/bin/true && echo "Rosetta works"`. If missing, run `/usr/sbin/softwareupdate --install-rosetta` and review Apple's prompt. |
| Storage | Keep the working game on the internal volume for import. For a fresh install, Netmarble lists 20 GB minimum and 50 GB recommended for the PC game. Allow extra room for the engine and patches. Check `df -h "$HOME"`. |
| Runtime | Specific BrokeMyArm Wine 12.0-rc3 build 1936ca18 with DXMT 0.81, a win64 Windows 10 profile, WineMetal and Direct3D 11 feature level 11.0. System Wine, Homebrew, CrossOver and a Windows VM are unnecessary. |
| Windows dependencies | Microsoft Visual C++ 2022 x86 and x64 are checked via the bottle registry. Missing packages are downloaded from Microsoft, hash checked and installed only in that bottle. The tested graphics path uses DXMT. |
| Netmarble | Internet access, a supported account and the official Windows launcher. Use default C: paths for the launcher and game. Login, verification, game files and updates stay under Netmarble's control. |
| Built-in Mac tools | The app uses system Perl, curl, tar, lsof, df, trash and other macOS utilities. Developer tools and GitHub CLI are only for building, publishing or accessing the private repo. |

See [Netmarble's PC requirements](https://stardive.netmarble.com/en/pcplay) and [Apple's Rosetta guidance](https://support.apple.com/en-us/102527). The PC specification is a Windows reference. It does not establish support for Wine.

## Installing on a fresh Mac

1. Open the app and choose **New installation**. If you have a working v0.1.2 installation, import it first instead.
2. Review the [third-party runtime release](https://github.com/Radikahn/brokeMyArm/releases/tag/engine-wine-12.0-rc3-dxmt-0.81-1936ca18) and obtain `local-wine-12.0-rc3-dxmt-0.81-1936ca18.tar.xz`. Keep the archive compressed. Choose it in the Mac app. The launcher checks the selected file and the staged copy against SHA-256 `c4aa30e05346f23097f627e463846bc2c01945292930f9809126e3d710f64335`. Keep the archive only if you want a backup.
3. The launcher initializes its private profile, checks graphics and sets up missing Visual C++ components. It asks Netmarble for its current installer via HTTPS. If the direct download is unavailable, use the official PC page it opens and select the newly downloaded Netmarble installer. Only select a file you trust.
4. Complete Netmarble Setup at the default C: path. If offered, uncheck the box that launches Netmarble at the end. The Mac app can open it after setup. Select **MONGIL: STAR DIVE** and keep the default game location. During setup the helper checks for STARDIVE and sets `PreferredRHI=dx11` while preserving other settings.
5. Keep the Mac window open. Sign in, download the game and press Launch Game in Netmarble. To end the session, quit the game and exit Netmarble from its tray. Closing only the publisher window may leave it running.

The app intentionally uses a separately acquired runtime for a fresh profile. Its Developer ID signature cannot cover a later Wine archive, Microsoft packages, Netmarble or the game. A hash confirms matching bytes. The publisher installer check verifies the HTTPS destination, Windows executable format, presence of a certificate table and subsequent cached-file continuity. It does not independently authenticate the signer's certificate. If macOS, Netmarble or a game security check blocks a component, stop. Keep system and game protections enabled.

## Storage and uninstall

| Location | Contents |
| --- | --- |
| `/Applications/Mongil Launcher.app` or `~/Applications/Mongil Launcher.app` | Replaceable app, helper and original Direct3D probe |
| `~/Library/Application Support/Mongil Launcher/` | Entire managed data root, including the imported v0.1.2 data |
| `Bottle/drive_c` inside the root | Windows files, Microsoft components, Netmarble, game downloads, saves, settings and sign-in state |
| `Engine-1936ca18`, `WineHome`, `Downloads`, `ShaderCache`, `Temp` | Private Wine + DXMT, Wine home, installer cache, shaders and working files |
| `Mongil-Report.txt` and `Previous-Report.txt` | Two local status reports. Open the latest under Tools. |

**Uninstall** — Back up local saves and exit every Netmarble session. Choose **Tools → Uninstall**. The default button is Cancel. Choose **Remove Data Only** to reset the managed installation or **Remove Data and App** to remove both. Everything inside the data folder goes to Trash, including any personal files manually placed in it. The app checks ownership, marker, expected top-level entries, the session lock and open Wine files before moving the root as one folder. It never walks Wine drive links to delete targets. If the app cannot move itself, quit and drag that app to Trash manually.

**Manual recovery** — If the app cannot open, quit all related processes, use Finder's Go to Folder with `~/Library/Application Support/Mongil Launcher` and inspect it first. Move only that specific folder and the app to Trash. To undo a removal, use Put Back before starting a new installation. To recover disk space, review just the relevant items in Trash and delete them when ready.

**Outside the managed root** — Original ZIPs, old script folders, browser downloads, selected archives, the repository checkout and DMGs stay where you put them. After verifying the new installation, remove the old script folders only if you have checked for other game data there. Earlier tests may have left `~/Library/Application Support/Mongil Mac Test` or an older kit's `Mongil Data`. Inspect these separately. Never delete shared `~/.wine` to clean up this launcher. The uninstaller leaves shared Rosetta, developer tools, unrelated Wine profiles, external game locations, account data on servers and macOS-managed caches and preferences alone. The app ID is `ph.devlin.MongilLauncher`.

A separate Wine profile keeps files together. Windows software still runs with your account's permissions and can access Mac files through Wine mappings. Use trusted software and keep personal files out of the bottle. The companion sends no reports and does not collect launcher credentials or game process output. The official client makes its own network connections.

## Troubleshooting

| Symptom | Action |
| --- | --- |
| v0.1.2 import refused | Select the original extracted folder, close the old Terminal session and exit Netmarble. Keep Support next to Mongil Data. Import never merges folders or copies across volumes. |
| Need to return to the old kit | Quit everything. In Finder move the managed data folder back inside the original v0.1.2 kit and rename it `Mongil Data`. Do this only if no folder of that name exists there. Never overwrite an installation. |
| Blank Netmarble window | Exit it fully, then choose **Tools → Open With Basic Launcher Graphics**. This adds `--disable-gpu` to Netmarble for one launch. |
| Setup says the launcher cannot close | Exit all sessions first. Use **Tools → Retry Netmarble Setup** only for incomplete setup. The Wine PowerShell compatibility setting is scoped to the installer process tree. |
| Required Program download links | These links alone do not establish a missing runtime. Use **Tools → Check Graphics** and **Show Latest Report**. A working game needs no additional standalone DirectX installer. |
| Setup interrupted | Use **Finish setup**. Completed profile and registry steps are checked before retrying. If the launcher file already exists, use **Open Netmarble** first. |
| Incomplete Wine engine | Quit everything, back up the managed folder and restore the trusted engine from a known-good backup. Keep the bottle and saves. The app refuses to overwrite a corrupt engine automatically. |
| Update the Mac app | Check **Tools → Check for Updates** and replace the app from the private release. The managed folder stays in place. |
| Graphics, login or game security error | Stop at any security warning. Record the exact error and review the local report. Avoid sharing login tokens, full bottle contents or account screenshots. |

## Verification and scope

The original v0.1.2 setup reached gameplay on the reference Mac. The native release needs a real post-import gameplay and relaunch check on that Mac. CI builds a local test image, mounts it, verifies the arm64 app, opens the native window and exercises real macOS file-in-use and Trash behavior with disposable files. Linux tests use simulated Wine, network and installer responses. Run `bash scripts/test.sh` for tests supported by your platform.

The launcher includes no game code, artwork, account material, preconfigured bottle, third-party Wine engine or Microsoft installer. It does not modify game executables or implement game authentication or security workarounds. This private project is independent of Netmarble, Apple and YAAGL. Check publisher rules and third-party licenses before sharing beyond the private test group.
