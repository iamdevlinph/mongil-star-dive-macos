# Third-party software

The license in LICENSE covers the original Mongil Launcher code, graphics probe and build scripts. The app includes its license and these notices in Contents/Resources.

## Included with the app

[Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/tree/2.11.0) handles updates to the Mac app. See Sparkle-LICENSE.txt in the bundle for the framework's copyright and permission notices. The build verifies the [published binary distribution](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0) before extracting it.

The Direct3D check is built from this project's [Probe](https://github.com/iamdevlinph/mongil-star-dive-macos/tree/v0.4.0/Probe) source. It calls Windows interfaces at runtime. The build does not include a Windows SDK.

## Obtained separately

- [BrokeMyArm runtime 1936ca18](https://github.com/Radikahn/brokeMyArm/releases/tag/engine-wine-12.0-rc3-dxmt-0.81-1936ca18) supplies Wine 12.0-rc3, DXMT 0.81, WineMetal and related libraries. See the archive's licenses/README.md, [runtime build sources](https://github.com/Radikahn/brokeMyArm/tree/a2d7e023f18c7aae78da2bacff152b24d4151f36/engine), [Wine](https://www.winehq.org/) and [DXMT](https://github.com/3Shain/dxmt). Each component retains its own license.
- [Microsoft Visual C++ redistributables](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) are downloaded from Microsoft when needed.
- The [Netmarble Launcher and MONGIL: STAR DIVE](https://stardive.netmarble.com/en/pcplay) are provided by Netmarble under its terms. All product names and trademarks belong to their respective owners.
- macOS, Metal and Rosetta come from Apple.

No game assets, account data, Netmarble installer, Microsoft redistributable or Wine runtime are included in this project's release downloads.
