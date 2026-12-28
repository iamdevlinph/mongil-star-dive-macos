# Mongil Launcher for Mac

A native, unofficial launcher for **MONGIL: STAR DIVE** on Apple silicon. It creates a dedicated Windows profile for Wine, checks graphics and opens Netmarble for sign-in, downloads, updates and play.

[Get the latest signed DMG](https://github.com/iamdevlinph/mongil-star-dive-macos/releases/latest) · [Build and sign](docs/RELEASE.md) · [Test results](https://github.com/iamdevlinph/mongil-star-dive-macos/actions/workflows/ci.yml) · [Official PC page](https://stardive.netmarble.com/en/pcplay)

## Install and play

Start with an Apple silicon Mac running macOS 15 or later, Rosetta, an internet connection and a Netmarble account. Plan for at least 50 GB of free space plus room for patches. The launcher keeps its Windows profile in your user account.

1. Download the DMG from the [private release page](https://github.com/iamdevlinph/mongil-star-dive-macos/releases/latest). Drag **Mongil Launcher** into Applications, eject the disk image and open the app.
2. Click **Start Setup**. Review the [Wine and DXMT release](https://github.com/Radikahn/brokeMyArm/releases/tag/engine-wine-12.0-rc3-dxmt-0.81-1936ca18). Use **Download .tar.xz** to get the matching archive. Leave it compressed.
3. Click **Choose Archive**, select `local-wine-12.0-rc3-dxmt-0.81-1936ca18.tar.xz` and confirm **Verify and Install**. The launcher checks the archive, creates your Windows profile and tests DirectX 11. A small teal window appears briefly.
4. Let setup install the Microsoft Visual C++ components and open Netmarble Setup. Keep its default C: location. If offered, uncheck the box to start Netmarble when setup completes. The Mac app can open it for you.
5. Sign in inside Netmarble, select **MONGIL: STAR DIVE** and install to the default game location. Wait for patches to finish and choose **Launch Game**. Keep the Mac window open while playing.
6. When finished, quit the game and exit Netmarble from its tray. Next time, open the Mac app and click **Open Netmarble**.

If setup stops, use **Finish setup** to continue. For a complete reset, back up local saves and use **Tools → Uninstall → Remove Data Only**. This moves the entire managed profile to Trash, including the game. You can then run **Start Setup** again. See [Storage and uninstall](#storage-and-uninstall) before resetting.

## Requirements

| Component | What you need |
| --- | --- |
| Mac | Apple silicon and macOS 15 or newer. Intel Macs and future macOS compatibility are unverified. |
| Rosetta | Required for the Intel Wine engine. The native Mac launcher runs as arm64. To check, run `/usr/bin/arch -x86_64 /usr/bin/true && echo "Rosetta works"`. If missing, run `/usr/sbin/softwareupdate --install-rosetta` and review Apple's prompt. |
| Storage | Netmarble lists 20 GB minimum and 50 GB recommended for the PC game. Allow extra room for the engine and patches. Check `df -h "$HOME"`. |
| Runtime | Specific BrokeMyArm Wine 12.0-rc3 build 1936ca18 with DXMT 0.81, a win64 Windows 10 profile, WineMetal and Direct3D 11 feature level 11.0. System Wine, Homebrew, CrossOver and a Windows VM are unnecessary. |
| Windows dependencies | Microsoft Visual C++ 2022 x86 and x64 are checked via the bottle registry. Missing packages are downloaded from Microsoft, hash checked and installed only in that bottle. The tested graphics path uses DXMT. |
| Netmarble | Internet access, a supported account and the official Windows launcher. Use default C: paths for the launcher and game. Login, verification, game files and updates stay under Netmarble's control. |
| Built-in Mac tools | The app uses system Perl, curl, tar, lsof, df, trash and other macOS utilities. Developer tools and GitHub CLI are only for building, publishing or accessing the private repo. |

See [Netmarble's PC requirements](https://stardive.netmarble.com/en/pcplay) and [Apple's Rosetta guidance](https://support.apple.com/en-us/102527). The PC specification is a Windows reference. It does not establish support for Wine.

## Runtime and downloads

The separately downloaded Wine archive must match SHA-256 `c4aa30e05346f23097f627e463846bc2c01945292930f9809126e3d710f64335`. The app checks the file before creating a data folder and again before extraction. You may remove the downloaded archive after setup.

The Mac app and its disk image have their own signatures. Wine, Microsoft packages, Netmarble and the game are acquired separately. The launcher checks the Netmarble installer’s HTTPS destination, Windows format, embedded certificate table and the hash of cached downloads. It cannot independently authenticate the Windows publisher. If the direct download is unavailable, use the official PC page that opens and select the installer you downloaded there.

Only use software you trust. Stop if macOS or the game blocks a component. Keep security protections enabled.

## Storage and uninstall

| Location | Contents |
| --- | --- |
| `/Applications/Mongil Launcher.app` or `~/Applications/Mongil Launcher.app` | Replaceable app, helper and original Direct3D probe |
| `~/Library/Application Support/Mongil Launcher/` | Managed data folder for this installation |
| `Bottle/drive_c` inside the root | Windows files, Microsoft components, Netmarble, game downloads, saves, settings and sign-in state |
| `Engine-1936ca18`, `WineHome`, `Downloads`, `ShaderCache`, `Temp` | Private Wine + DXMT, Wine home, installer cache, shaders and working files |
| `Mongil-Report.txt` and `Previous-Report.txt` | Two local status reports. Open the latest under Tools. |

**Uninstall** — Back up local saves and exit every Netmarble session. Choose **Tools → Uninstall**. The default button is Cancel. Choose **Remove Data Only** to reset the managed installation or **Remove Data and App** to remove both. Everything inside the data folder goes to Trash, including any personal files manually placed in it. The app checks ownership, marker, expected top-level entries, the session lock and open Wine files before moving the root as one folder. It never walks Wine drive links to delete targets. If the app cannot move itself, quit and drag that app to Trash manually.

**Manual recovery** — If the app cannot open, quit all related processes, use Finder's Go to Folder with `~/Library/Application Support/Mongil Launcher` and inspect it first. Move only that specific folder and the app to Trash. To undo a removal, use Put Back before starting a new installation. To recover disk space, review just the relevant items in Trash and delete them when ready.

**Other files** — Browser downloads, the selected archive, DMGs and source checkouts stay where you put them. The uninstaller leaves shared Rosetta, developer tools, unrelated Wine profiles, external game locations, account data on servers and macOS-managed caches and preferences alone. The app ID is `ph.devlin.MongilLauncher`.

A separate Wine profile keeps files together. Windows software still runs with your account's permissions and can access Mac files through Wine mappings. Use trusted software and keep personal files out of the bottle. The companion sends no reports and does not collect launcher credentials or game process output. The official client makes its own network connections.

## Troubleshooting

| Symptom | Action |
| --- | --- |
| Wrong or damaged runtime | Use **Start Setup → Download .tar.xz** and select the complete, compressed file. |
| Blank Netmarble window | Exit it fully, then choose **Tools → Open With Basic Launcher Graphics**. This adds `--disable-gpu` to Netmarble for one launch. |
| Setup says the launcher cannot close | Exit all sessions first. Use **Tools → Retry Netmarble Setup** only for incomplete setup. The Wine PowerShell compatibility setting is scoped to the installer process tree. |
| Required Program download links | These links alone do not establish a missing runtime. Use **Tools → Check Graphics** and **Show Latest Report**. A working game needs no additional standalone DirectX installer. |
| Setup interrupted | Use **Finish setup**. Completed profile and registry steps are checked before retrying. If the launcher file already exists, use **Open Netmarble** first. |
| Incomplete Wine engine | Quit everything, back up the managed folder and restore the trusted engine from a known-good backup. Keep the bottle and saves. The app refuses to overwrite a corrupt engine automatically. |
| Update the Mac app | Check **Tools → Check for Updates** and replace the app from the private release. The managed folder stays in place. |
| Graphics, login or game security error | Stop at any security warning. Record the exact error and review the local report. Avoid sharing login tokens, full bottle contents or account screenshots. |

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

## Verification and scope

A live play test requires a Mac, the game download and a Netmarble account. CI builds a local test image, mounts it, verifies the arm64 app, opens the native window and exercises real macOS file-in-use and Trash behavior with disposable files. Linux tests use simulated Wine, network and installer responses. Run `bash scripts/test.sh` for tests supported by your platform.

The launcher includes no game code, artwork, account material, preconfigured bottle, third-party Wine engine or Microsoft installer. It does not modify game executables or implement game authentication or security workarounds. This private project is independent of Netmarble, Apple and YAAGL. Check publisher rules and third-party licenses before sharing beyond the private test group.
