import AppKit
import Sparkle
import SwiftUI

@MainActor
final class LauncherUpdates: NSObject, ObservableObject, SPUUpdaterDelegate {
    static let shared = LauncherUpdates()
    private let preference = "CheckPrivateLauncherOnLaunch"
    @Published private(set) var automatic = UserDefaults.standard.bool(forKey: "CheckPrivateLauncherOnLaunch")
    @Published private(set) var checking = false
    @Published private(set) var presenting = false
    let available = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil
    private var attemptedLaunchCheck = false
    private var release: PrivateRelease?
    private var started = false
    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)

    func setAutomatic(_ enabled: Bool) {
        if enabled && !authorize(onLaunch: true) { return }
        automatic = enabled
        UserDefaults.standard.set(enabled, forKey: preference)
        if enabled { check() }
    }

    func checkOnLaunch() {
        guard !attemptedLaunchCheck, available, automatic else { return }
        attemptedLaunchCheck = true
        check(background: true)
    }

    private func authorize(onLaunch: Bool) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Use GitHub CLI for private updates?"
        alert.informativeText = "Mongil Launcher will use your signed-in GitHub CLI account to check its private releases \(onLaunch ? "each time you open the app" : "this time"). The token stays in memory during the check. Sparkle updates only the Mac app. Netmarble handles the game."
        alert.addButton(withTitle: onLaunch ? "Enable" : "Check Now")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }

    func check(background: Bool = false) {
        guard !checking, !presenting, !Controller.shared.busy else { return }
        guard available else { NSWorkspace.shared.open(Controller.releases); return }
        guard automatic || (!background && authorize(onLaunch: false)) else { return }
        checking = true
        Task {
            defer { checking = false }
            do {
                let token = try await Task.detached { try Self.githubCredential() }.value
                let current = try await PrivateRelease.latest(token: token)
                // A player may have clicked Start Setup or Open Netmarble while the API was loading.
                guard !Controller.shared.busy, !background || automatic else { return }
                release = current
                let updater = controller.updater
                if !started {
                    try updater.start()
                    started = true
                }
                guard updater.canCheckForUpdates else { throw URLError(.resourceUnavailable) }
                presenting = true
                updater.httpHeaders = ["Accept": "application/octet-stream", "Authorization": "Bearer " + token]
                if background { updater.checkForUpdatesInBackground() }
                else { updater.checkForUpdates() }
            } catch {
                release = nil
                if !background && !Controller.shared.busy { showFallback() }
            }
        }
    }

    // Never use a shell, a binary from the Wine profile, or a command-line argument for the token.
    private nonisolated static func githubCredential() throws -> String {
        let paths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]
        guard let path = paths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            throw URLError(.fileDoesNotExist)
        }
        let process = Process()
        let pipe = Pipe()
        let home = FileManager.default.homeDirectoryForCurrentUser
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = ["auth", "token", "--hostname", "github.com"]
        process.currentDirectoryURL = home
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": home.path,
                               "GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let token = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard process.terminationStatus == 0, !token.isEmpty, token.utf8.allSatisfy({ (33...126).contains($0) })
        else { throw URLError(.userAuthenticationRequired) }
        return token
    }

    private func showFallback() {
        let alert = NSAlert()
        alert.messageText = "Couldn’t check the private release"
        alert.informativeText = "Check your connection and sign in with gh auth login using an account with access to the repository. You can also get the signed DMG from GitHub. Your game installation is unchanged."
        alert.addButton(withTitle: "Open GitHub Releases")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(Controller.releases) }
    }

    func feedURLString(for updater: SPUUpdater) -> String? {
        release?.feed.absoluteString ?? PrivateRelease.api + "/assets/0"
    }

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard presenting, release != nil, !Controller.shared.busy else { throw URLError(.cancelled) }
    }

    func updater(_ updater: SPUUpdater, shouldDownloadReleaseNotesForUpdate updateItem: SUAppcastItem) -> Bool { false }

    func updater(_ updater: SPUUpdater, willDownloadUpdate item: SUAppcastItem, with request: NSMutableURLRequest) {
        guard let release else { request.setValue(nil, forHTTPHeaderField: "Authorization"); return }
        release.prepare(request)
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        updater.httpHeaders = nil
        release = nil
        presenting = false
    }
}
