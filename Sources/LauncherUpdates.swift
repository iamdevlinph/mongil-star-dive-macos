import AppKit
import Sparkle
import SwiftUI

@MainActor
final class LauncherUpdates: NSObject, ObservableObject, SPUUpdaterDelegate {
    static let shared = LauncherUpdates()
    private static let preference = "CheckLauncherOnLaunch"
    @Published private(set) var automatic = UserDefaults.standard.bool(forKey: LauncherUpdates.preference)
    @Published private(set) var checking = false
    @Published private(set) var presenting = false
    let available = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil &&
        Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String == UpdatePolicy.feed
    private var attemptedLaunchCheck = false
    private var started = false
    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)

    func setAutomatic(_ enabled: Bool) {
        automatic = enabled
        UserDefaults.standard.set(enabled, forKey: Self.preference)
        if enabled { check() }
    }

    func checkOnLaunch() {
        guard !attemptedLaunchCheck, available, automatic else { return }
        attemptedLaunchCheck = true
        check(background: true)
    }

    func check(background: Bool = false) {
        guard !presenting, !Controller.shared.busy else { return }
        guard available else { NSWorkspace.shared.open(Controller.releases); return }
        let updater = controller.updater
        do {
            if !started {
                try updater.start()
                started = true
            }
            guard updater.canCheckForUpdates else { throw URLError(.resourceUnavailable) }
            presenting = true
            checking = true
            if background { updater.checkForUpdatesInBackground() }
            else { updater.checkForUpdates() }
        } catch {
            if !background { NSWorkspace.shared.open(Controller.releases) }
        }
    }

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard presenting, !Controller.shared.busy else { throw URLError(.cancelled) }
    }

    func updater(_ updater: SPUUpdater, shouldProceedWithUpdate item: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
        guard presenting, !Controller.shared.busy, UpdatePolicy.accepts(item.fileURL, version: item.versionString)
        else { throw URLError(.badURL) }
    }

    func updater(_ updater: SPUUpdater, shouldDownloadReleaseNotesForUpdate updateItem: SUAppcastItem) -> Bool { false }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        checking = false
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        checking = false
        presenting = false
    }
}
