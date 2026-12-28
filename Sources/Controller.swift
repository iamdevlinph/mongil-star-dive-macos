import SwiftUI
import AppKit

struct Installation: Decodable {
    var state: String
    var engine: Int = 0
    var report: Int = 0
    var free: Int? = nil
    var hasLauncher: Bool { state == "game" || state == "launcher" }
    var hasData: Bool { hasLauncher || state == "partial" }
}

@MainActor
final class Controller: ObservableObject {
    static let shared = Controller()
    static let project = "https://github.com/iamdevlinph/mongil-star-dive-macos"
    static let releases = URL(string: project + "/releases")!
    static let engineURL = URL(string: "https://github.com/Radikahn/brokeMyArm/releases/tag/engine-wine-12.0-rc3-dxmt-0.81-1936ca18")!
    static let data = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Mongil Launcher", isDirectory: true)
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"

    @Published private(set) var install = Installation(state: "loading")
    @Published private(set) var busy = false
    @Published private(set) var stage = 0
    @Published private(set) var activity = ""
    @Published private(set) var log: [String] = []
    @Published private(set) var issue: String?
    @Published var showDetails = false
    @Published var showSetup = false
    private var scanning = false
    var blocked: Bool { busy || scanning || install.state == "loading" }

    func refresh() {
        guard !busy, !scanning else { return }
        scanning = true
        run(["--status"]) { [weak self] code, text in
            guard let self else { return }
            self.scanning = false
            if code == 0, let result = try? JSONDecoder().decode(Installation.self, from: Data(text.utf8)) {
                if self.install.state == "blocked" { self.issue = nil }
                self.install = result
            } else {
                self.install = Installation(state: "blocked")
                self.issue = Self.reason(text)
            }
        }
    }

    func start(_ command: String, path: URL? = nil, removeApp: Bool = false) {
        guard !blocked else { return }
        busy = true
        stage = 0
        issue = nil
        log = []
        switch command {
        case "--import": activity = "Checking your existing installation"
        case "--trash-data": activity = "Checking for open Wine sessions"
        default: activity = "Preparing your Mac"
        }
        let arguments = [command] + (path.map { [$0.path] } ?? [])
        run(arguments) { [weak self] code, text in
            guard let self else { return }
            self.busy = false
            self.stage = 0
            if code != 0 {
                self.issue = Self.reason(text)
                self.activity = "Action stopped"
            } else {
                switch command {
                case "--import": self.activity = "Import complete. You can open Netmarble."
                case "--check-only": self.activity = "DirectX 11 graphics check passed."
                case "--trash-data":
                    self.activity = "Installation moved to Trash."
                    if removeApp { self.trashApp() }
                default: self.activity = "Netmarble session ended."
                }
            }
            self.refresh()
        }
    }

    private static func reason(_ text: String) -> String {
        let line = text.split(separator: "\n").last(where: { $0.contains("Stopped  ") })
        return line.map { String($0).replacingOccurrences(of: "Stopped  ", with: "").trimmingCharacters(in: .whitespaces) }
            ?? "Could not read the launcher response. Check the app and folder permissions."
    }

    private func receive(_ line: String) {
        let message = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        log.append(message)
        if message.hasPrefix("["), let step = Int(message.dropFirst().prefix(1)), (1...6).contains(step) {
            stage = step
            activity = String(message.dropFirst(5)).trimmingCharacters(in: .whitespaces)
        }
        if message.hasPrefix("Opening the official") { activity = "Netmarble session" }
    }

    // Read continuously on a background queue. Keep complete UTF-8 lines intact even at pipe boundaries.
    private func run(_ arguments: [String], completion: @escaping @MainActor (Int32, String) -> Void) {
        guard let backend = Bundle.main.url(forResource: "Launcher", withExtension: "pl") else {
            completion(1, "Stopped  App resources are missing. Reinstall Mongil Launcher.")
            return
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let user = NSUserName()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
            proc.arguments = [backend.path] + arguments
            proc.environment = ["HOME": home, "USER": user, "LOGNAME": user, "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
                                "LANG": "en_US.UTF-8", "TMPDIR": NSTemporaryDirectory()]
            proc.currentDirectoryURL = URL(fileURLWithPath: home)
            proc.standardInput = FileHandle.nullDevice
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = FileHandle.nullDevice
            do { try proc.run() } catch {
                DispatchQueue.main.async { completion(1, "Stopped  Could not start the macOS Perl runtime.") }
                return
            }
            var bytes = Data()
            var lines = Data()
            while true {
                let chunk = pipe.fileHandleForReading.availableData
                if chunk.isEmpty { break }
                bytes.append(chunk)
                guard arguments.first != "--status" else { continue }
                lines.append(chunk)
                while let lf = lines.firstIndex(of: 10) {
                    let message = String(decoding: lines[..<lf], as: UTF8.self)
                    lines.removeSubrange(...lf)
                    DispatchQueue.main.async { [weak self] in self?.receive(message) }
                }
            }
            proc.waitUntilExit()
            let code = proc.terminationStatus
            let output = String(decoding: bytes, as: UTF8.self)
            DispatchQueue.main.async { completion(code, output) }
        }
    }

    func importKit() {
        let panel = NSOpenPanel()
        panel.title = "Choose your v0.1.2 installation"
        panel.message = "Select the extracted Mongil-Mac-v0.1.2 folder containing Support and Mongil Data."
        panel.prompt = "Review Move"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        guard panel.runModal() == .OK, let source = panel.url else { return }
        let from = source.lastPathComponent == "Mongil Data" ? source : source.appendingPathComponent("Mongil Data")
        let alert = NSAlert()
        alert.messageText = "Move this installation into Mongil Launcher?"
        alert.informativeText = "Quit Netmarble, the game and the old test first. Only select your own trusted v0.1.2 installation. It contains executable code.\n\nFrom\n\(from.path)\n\nTo\n\(Self.data.path)\n\nThis moves the existing files. Stop using the old .command scripts after the move."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Move Installation")
        if alert.runModal() == .alertSecondButtonReturn { start("--import", path: source) }
    }

    func chooseRuntime() {
        let panel = NSOpenPanel()
        panel.title = "Choose the Wine + DXMT archive"
        panel.message = "Select the original .tar.xz file for build 1936ca18. The archive will be verified before extraction."
        panel.prompt = "Verify and Install"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let file = panel.url else { return }
        showSetup = false
        start("--setup", path: file)
    }

    func retry() {
        let alert = NSAlert()
        alert.messageText = "Run Netmarble Setup again?"
        alert.informativeText = "Use this for an incomplete installation. This may change the installed Windows launcher. Existing game files stay in the bottle."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Retry Setup")
        if alert.runModal() == .alertSecondButtonReturn { start("--retry-setup") }
    }

    func reveal(report: Bool = false) {
        let url = report ? Self.data.appendingPathComponent("Mongil-Report.txt") : Self.data
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func uninstall() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Move your entire installation to Trash?"
        alert.informativeText = "This includes Wine, Netmarble, game files, local saves, sign-in data, reports and everything else inside\n\n\(Self.data.path)\n\nBack up any saves first. Files remain in Trash until you delete them. Shared tools and files outside this folder stay in place."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Remove Data Only").hasDestructiveAction = true
        alert.addButton(withTitle: "Remove Data and App").hasDestructiveAction = true
        let answer = alert.runModal()
        if answer == .alertSecondButtonReturn || answer == .alertThirdButtonReturn {
            start("--trash-data", removeApp: answer == .alertThirdButtonReturn)
        }
    }

    private func trashApp() {
        let fm = FileManager.default
        let app = Bundle.main.bundleURL
        let paths = [URL(fileURLWithPath: "/Applications"), fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        do {
            guard Bundle.main.bundleIdentifier == "ph.devlin.MongilLauncher",
                  app.lastPathComponent == "Mongil Launcher.app",
                  paths.contains(where: { $0.standardizedFileURL.path == app.deletingLastPathComponent().standardizedFileURL.path }),
                  try app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false else {
                throw CocoaError(.fileWriteNoPermission)
            }
            try fm.trashItem(at: app, resultingItemURL: nil)
            NSApp.terminate(nil)
        } catch {
            issue = "The data is in Trash. Quit and move Mongil Launcher.app to Trash in Finder to finish."
        }
    }
}
