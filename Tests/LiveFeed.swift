// Only compiled in the disposable macOS release test. Use an older host version
// to exercise Sparkle's real discovery path. Never launch or install the ZIP.
import AppKit
import Sparkle

@main
@MainActor
final class Probe: NSObject, SPUUpdaterDelegate {
    static let probe = Probe()
    private var current: SignedFeed!
    private var result: String?
    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: nil)

    static func main() {
        _ = NSApplication.shared
        Task { await probe.run() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 45) { print("Feed check timed out."); exit(2) }
        NSApp.run()
    }

    func run() async {
        do {
            let token = ProcessInfo.processInfo.environment["GH_TOKEN"]!
            current = try await SignedFeed(token: token)
            print("Resolved private release asset on GitHub CDN.")
            let updater = controller.updater
            try updater.start()
            guard updater.canCheckForUpdates else { exit(3) }
            updater.checkForUpdateInformation()
        } catch {
            print("GitHub release lookup or updater start failed", (error as NSError).domain, (error as NSError).code)
            exit(4)
        }
    }

    func feedURLString(for updater: SPUUpdater) -> String? { current.url.absoluteString }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        guard item.versionString == CommandLine.arguments[1], let url = item.fileURL else { exit(5) }
        let request = NSMutableURLRequest(url: url)
        current.prepare(request)
        guard request.url == current.release.archive else { exit(6) }
        result = item.versionString
        Task {
            do {
                let (received, response) = try await URLSession.shared.data(for: request as URLRequest)
                let expected = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
                guard (response as? HTTPURLResponse)?.statusCode == 200, received == expected else { exit(7) }
                print("Sparkle accepted the private feed and found version \(item.versionString). Authenticated ZIP matched the signed build.")
                exit(0)
            } catch { print("Private ZIP request failed", (error as NSError).code); exit(8) }
        }
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        if result == nil {
            var cause = error as NSError?
            while let problem = cause {
                print("Sparkle check failed", problem.domain, problem.code)
                cause = problem.userInfo[NSUnderlyingErrorKey] as? NSError
            }
            exit(9)
        }
    }
}
