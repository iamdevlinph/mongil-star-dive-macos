import AppKit
import CoreGraphics

// GitHub-hosted Mac only. Launch the real window, inspect just this PID's
// on-screen geometry, then close it without selecting a file or starting Wine.
let app = URL(fileURLWithPath: CommandLine.arguments[1])
let config = NSWorkspace.OpenConfiguration()
config.createsNewApplicationInstance = true
config.activates = true
var instance: NSRunningApplication?
var failure: Error?
NSWorkspace.shared.openApplication(at: app, configuration: config) { process, error in
    instance = process
    failure = error
}

let deadline = Date().addingTimeInterval(20)
while Date() < deadline {
    RunLoop.main.run(until: Date().addingTimeInterval(0.25))
    if let error = failure { print(error.localizedDescription); exit(1) }
    guard let process = instance else { continue }
    if process.isTerminated { print("Unexpected app exit"); exit(1) }
    guard process.isFinishedLaunching else { continue }
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    for info in list {
        guard info[kCGWindowOwnerPID as String] as? Int32 == process.processIdentifier,
              let rect = info[kCGWindowBounds as String] as? [String: Double],
              let width = rect["Width"], let height = rect["Height"],
              width >= 790, height >= 490 else { continue }
        print("Native window visible on screen, \(Int(width)) × \(Int(height)) pt.")
        _ = process.terminate()
        exit(0)
    }
}
_ = instance?.terminate()
print("No launch window detected within 20 seconds.")
exit(1)
