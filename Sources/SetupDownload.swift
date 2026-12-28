import Foundation

struct SetupDownload: Identifiable {
    enum State: String { case waiting, downloading, checking, selecting, downloaded, cached, selected, installed, failed }
    let id: String
    let name: String
    var state: State = .waiting
    var bytes: Int64 = 0

    static let all = [
        SetupDownload(id: "wine", name: "Wine + DXMT"),
        SetupDownload(id: "x86", name: "Microsoft Visual C++ (x86)"),
        SetupDownload(id: "x64", name: "Microsoft Visual C++ (x64)"),
        SetupDownload(id: "netmarble", name: "Netmarble Launcher")
    ]

    init(id: String, name: String) { self.id = id; self.name = name }

    init?(event: String) {
        let parts = event.split(separator: "\t", omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0] == "@download",
              let item = Self.all.first(where: { $0.id == parts[1] }),
              let state = State(rawValue: String(parts[2])),
              let count = Int64(parts[3]), count >= 0 && count <= 700_000_000 else { return nil }
        self = item
        self.state = state
        bytes = count
    }

    var active: Bool { [.downloading, .checking, .selecting].contains(state) }
    var failed: Bool { state == .failed }
    var complete: Bool { [.downloaded, .cached, .selected, .installed].contains(state) }
    private var size: String {
        bytes > 0 ? "  ·  " + ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) : ""
    }
    var caption: String {
        switch state {
        case .waiting: return "Waiting"
        case .downloading: return "Downloading" + size
        case .checking: return "Checking" + size
        case .selecting: return "Waiting for installer"
        case .downloaded: return (id == "netmarble" ? "Downloaded" : "Downloaded & verified") + size
        case .cached: return "Using saved download" + size
        case .selected: return "Installer selected" + size
        case .installed: return "Already installed"
        case .failed: return "Failed"
        }
    }
    var description: String {
        switch state {
        case .checking: return "Checking the download for \(name)…"
        case .selecting: return "Get the Windows installer from Netmarble’s official page, then select that file."
        default: return "Downloading \(name). Keep this window open."
        }
    }
}
