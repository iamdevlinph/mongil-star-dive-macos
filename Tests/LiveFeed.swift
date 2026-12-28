// A disposable, older host exercises Sparkle discovery without installing the update.
import AppKit
import Sparkle

@main
@MainActor
final class Probe: NSObject, SPUUpdaterDelegate {
    static let probe = Probe()
    private var found = false
    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)

    static func main() {
        _ = NSApplication.shared
        Task { probe.run() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) { print("Feed check timed out."); exit(2) }
        NSApp.run()
    }

    func run() {
        do {
            guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String == UpdatePolicy.feed else { exit(1) }
            let updater = controller.updater
            try updater.start()
            guard updater.canCheckForUpdates else { exit(3) }
            updater.checkForUpdateInformation()
        } catch {
            print("Updater start failed", (error as NSError).domain, (error as NSError).code)
            exit(4)
        }
    }

    // Public discovery uses the unmodified app's SUFeedURL.
    func feedURLString(for updater: SPUUpdater) -> String? {
        ProcessInfo.processInfo.environment["STAGED_FEED"]
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        guard item.versionString == CommandLine.arguments[1], let url = item.fileURL,
              UpdatePolicy.accepts(url, version: item.versionString) else { exit(5) }
        print("Sparkle accepted the signed feed and found the expected launcher ZIP for \(item.versionString).")
        found = true
        if ProcessInfo.processInfo.environment["STAGED_FEED"] != nil { exit(0) }
        Task {
            do {
                let config = URLSessionConfiguration.ephemeral
                config.urlCredentialStorage = nil
                config.httpCookieStorage = nil
                let (received, response) = try await URLSession(configuration: config).data(from: url)
                let expected = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
                guard (response as? HTTPURLResponse)?.statusCode == 200, received == expected else { exit(7) }
                print("Anonymous ZIP request matched the verified download.")
                exit(0)
            } catch { print("ZIP request failed", (error as NSError).code); exit(8) }
        }
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        if !found {
            var cause = error as NSError?
            while let problem = cause {
                print("Sparkle check failed", problem.domain, problem.code)
                cause = problem.userInfo[NSUnderlyingErrorKey] as? NSError
            }
            exit(9)
        }
    }
}
