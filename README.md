# Mongil Launcher for Mac

An unofficial, experimental Mac launcher for **MONGIL: STAR DIVE** on Apple silicon. One click prepares a dedicated Wine installation and opens the official Netmarble Launcher. You sign in, download the game, install patches and play there.

> [!WARNING]
> **Netmarble does not officially support MONGIL: STAR DIVE on macOS.** Use this launcher and any third-party tools, including Wine and DXMT, **at your own risk**.
>
> Netmarble may restrict your account if it considers a tool unauthorized. Review Netmarble's [Terms of Service](https://help.netmarble.com/en/terms/terms_of_service_en) and [Launcher License Agreement](https://help.netmarble.com/en/terms/eula_nlauncher_en) before playing.

[Download the latest signed DMG](https://github.com/iamdevlinph/mongil-star-dive-macos/releases/latest) · [Requirements](#requirements) · [Downloads and trust](#runtime-and-downloads) · [Uninstall](#storage-and-uninstall) · [Troubleshooting](#troubleshooting) · [Build and release](docs/RELEASE.md)

> **Before setup**
>
> Apple notarization covers the Mac app and disk image. The separately downloaded Wine runtime includes unsigned code and runs with your Mac account's permissions. Review the [runtime](#runtime-and-downloads) before installing it. Stop if macOS or the game blocks a component. Keep security protections enabled.

![Mongil Launcher on first launch with the Start Setup button and download review link](docs/screenshots/first-launch.png)

## Requirements

- An Apple silicon Mac with macOS 15 or later and [Rosetta](https://support.apple.com/en-us/102527) for the Intel Wine engine. Run `/usr/bin/arch -x86_64 /usr/bin/true` to check Rosetta. If needed, run `/usr/sbin/softwareupdate --install-rosetta` and review Apple's prompt.
- At least 50 GB of free space plus room for patches, an internet connection and access to the official [PC client](https://stardive.netmarble.com/en/pcplay).
- No separate Wine install, Windows VM, Homebrew, GitHub account or developer tools are needed to use a published build.

Netmarble does not provide this project. Compatibility can change with any game, launcher or macOS update. See also Netmarble's [PC terms](https://help.netmarble.com/en/terms/terms_of_service_pc_en).

## Install and play

1. Open the latest DMG, drag **Mongil Launcher** into Applications, eject the disk image and launch the app from Applications.
2. Choose **Start Setup**. The app downloads Wine and DXMT, prepares a Windows 10 profile, briefly shows a teal graphics test window and installs missing Visual C++ runtimes.
3. Follow Netmarble's installer. Keep its default C: location. If offered, uncheck the option to open Netmarble when setup finishes. The Mac app will open it for you.
4. Sign in only inside Netmarble. Select **MONGIL: STAR DIVE**, keep the default game location, wait for patches and select **Launch Game**. Keep the Mac window open while playing.
5. Quit the game and exit Netmarble from its tray when finished. For later sessions, select **Open Netmarble**.

The Mac app shows each download, bytes received, verification and reused components. **Activity** shows details. If a transfer stops, choose **Finish Setup**. Setup rechecks completed components and restarts incomplete downloads.

| Setup progress | Ready to play |
| --- | --- |
| ![Wine and Visual C++ x86 complete, x64 downloading, Netmarble waiting](docs/screenshots/preparing.png) | ![Game files detected with Open Netmarble](docs/screenshots/installed.png) |

The screenshots use sample data in the native app. Netmarble displays the game's own download and patch progress.

## Update Mongil Launcher

**Upgrading from a private test build through v0.3.1?** Quit both launchers and replace the Mac app once using the latest DMG. Leave the data folder in place. Those earlier releases are historical test builds. In particular, v0.3.0 had a broken update check.

From v0.4.0, choose **Tools → Check for Updates**. **Check for Launcher Updates on Launch** is optional and starts off. Sparkle uses the [public signed feed](https://github.com/iamdevlinph/mongil-star-dive-macos/releases/latest/download/appcast.xml) and asks before installing an update. It updates only the Mac app. Close the game and exit Netmarble before updating. You can always use **Tools → GitHub Releases** to replace the app manually.

## Runtime and downloads

Setup uses HTTPS downloads and checks SHA-256 values embedded in the launcher. Inspect the exact URLs and expected hashes in [Launcher.pl](Resources/Launcher.pl).

| Component | What setup checks |
| --- | --- |
| [Wine 12.0-rc3 and DXMT 0.81](https://github.com/Radikahn/brokeMyArm/releases/tag/engine-wine-12.0-rc3-dxmt-0.81-1936ca18) | Verifies the archive before extraction, then tests Direct3D 11 feature level 11.0, WineMetal and window presentation. |
| Visual C++ 2022 x86 and x64 | Checks both registry entries. Missing redistributables come from Microsoft and are verified before installation in the dedicated profile. |
| Netmarble setup | Follows HTTPS redirects within netmarble.com. The file must match a reviewed installer whether downloaded, cached or selected manually. A changed installer requires a launcher update. Installed Netmarble and game updates remain under the publisher's control. |

The [runtime review](https://github.com/iamdevlinph/mongil-star-dive-macos/actions/runs/52265452380) found unsigned Wine and WineMetal binaries and an ad hoc signature on wineserver. Gatekeeper rejected the three individual components on the test Mac. The archive checksum identifies the tested download. It cannot establish Apple approval. A dedicated Wine profile keeps files together, while Windows programs can still access Mac files through Wine mappings.

For the v0.4.0 Netmarble installer, Windows verified an Authenticode signature from Netmarble Corporation and macOS downloaded matching bytes. Setup checks the reviewed hash locally. If the direct download is unavailable, the app can open the publisher's PC page and let you pick its installer. The same hash check applies.

## Storage and uninstall

The managed installation lives in **`~/Library/Application Support/Mongil Launcher/`**. Select **Show data folder** to open it. Keep default C: locations and avoid placing unrelated files here.

| Location | Contents |
| --- | --- |
| `Bottle/drive_c` | Windows profile, Microsoft components, Netmarble, game files, local saves, settings and sign-in state |
| `Engine-1936ca18`, `WineHome`, `Downloads`, `ShaderCache`, `Temp` | Wine and DXMT, caches and temporary files |
| `Mongil-Report.txt` and `Previous-Report.txt` | Local activity reports |
| `/Applications/Mongil Launcher.app` or `~/Applications/Mongil Launcher.app` | Replaceable Mac app, Sparkle, setup helper, graphics probe and licenses |

**Back up local saves first.** Exit all game and Netmarble sessions. Choose **Tools → Uninstall** and select **Remove Data Only** for a reset or **Remove Data and App** for both. The app checks the folder identity, owner, session lock and open files before moving the entire managed folder to Trash. Anything added to that folder goes with it. The app never follows Wine drive links to delete their targets.

If the app cannot open, quit related processes and use Finder's Go to Folder to inspect the exact managed folder above. Move only that folder and the Mac app to Trash. Restore with **Put Back** before starting a new installation. Delete the relevant items in Trash when ready to reclaim space.

Rosetta, unrelated Wine profiles, files installed elsewhere, DMGs, browser downloads, macOS-managed caches and preferences, and server-side account data remain. The bundle ID is `ph.devlin.MongilLauncher`.

## Troubleshooting

| Symptom | Action |
| --- | --- |
| Blank Netmarble window | Exit it fully and choose **Tools → Open With Basic Launcher Graphics** for one session. |
| Setup reports that Netmarble cannot close | Exit every session. If setup is incomplete, choose **Tools → Retry Netmarble Setup**. |
| Visual C++ or DirectX download links appear | These links alone do not indicate a missing component. Check **Tools → Check Graphics** and **Show Latest Report**. If the game plays, leave the working setup alone. |
| Netmarble installer checksum mismatch | Stop and check for an updated Mac launcher. An installer selected by hand must also match. |
| Interrupted setup or incomplete engine | Try **Finish Setup** for a partial download. If the installed engine is damaged, back up the profile before any reset. |
| Login, game security or macOS security warning | Stop. Record the error without sharing account details. Leave security protections enabled. |

The launcher sends no diagnostic reports and does not capture Netmarble credentials or game output. Update checks contact GitHub. The official client makes its own network requests. For help, include your Mac chip, macOS and launcher versions, the failed step and a redacted error. Keep account screenshots, tokens, certificates and profile files private.

## Build a local copy

On an Apple silicon Mac with Apple's command line developer tools, run the following or double-click **Build Local.command** in an existing checkout.

```bash
git clone https://github.com/iamdevlinph/mongil-star-dive-macos.git
cd mongil-star-dive-macos
bash scripts/local.sh
```

The local build runs tests, fetches the checksum-pinned Sparkle framework and creates an ad hoc test DMG. Without a Sparkle public key, the update command opens GitHub Releases. [CI](https://github.com/iamdevlinph/mongil-star-dive-macos/actions/workflows/ci.yml) tests setup with simulated dependencies, builds the Mac app, mounts a test image, opens the native window and checks uninstall guards with disposable files. See [release verification](docs/RELEASE.md) for test limits.

## License

Copyright © 2026 Devlin Pajaron. Original launcher code is free software under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`), without warranty. Corresponding source, including the build scripts and graphics probe, is available at each release tag from v0.4.0 onward. See [third-party notices](THIRD_PARTY.md) for Sparkle and separately acquired software. This project includes no game artwork, game code or publisher installers.
