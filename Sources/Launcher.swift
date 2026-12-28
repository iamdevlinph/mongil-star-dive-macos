import SwiftUI
import AppKit

@main
struct MongilLauncher: App {
    @NSApplicationDelegateAdaptor(LauncherDelegate.self) private var delegate
    @StateObject private var model = Controller.shared
    @StateObject private var updates = LauncherUpdates.shared

    var body: some Scene {
        Window("Mongil Launcher", id: "launcher") {
            LauncherWindow(model: model, updates: updates)
                .frame(width: 800, height: 504)
                .preferredColorScheme(.dark)
                .onAppear { model.refresh() }
                .task { updates.checkOnLaunch() }
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { updates.check() }
                    .disabled(model.blocked || updates.checking)
            }
            CommandGroup(replacing: .help) {
                Link("Setup and Troubleshooting", destination: URL(string: Controller.project + "#readme")!)
            }
        }
    }
}

@MainActor
final class LauncherDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard Controller.shared.busy else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "A session is still active"
        alert.informativeText = "Let setup finish or exit Netmarble from its tray. The launcher will stay open until you close it again."
        alert.runModal()
        if let window = sender.windows.first(where: { $0.title == "Mongil Launcher" }) {
            window.makeKeyAndOrderFront(nil)
        }
        return .terminateCancel
    }
}

private let mint = Color(red: 0.47, green: 0.95, blue: 0.86)
private let ink = Color(red: 0.036, green: 0.069, blue: 0.126)
private let secondaryText = Color(red: 0.69, green: 0.76, blue: 0.84)

private struct LauncherWindow: View {
    @ObservedObject var model: Controller
    @ObservedObject var updates: LauncherUpdates
    private var installation: Installation { model.install }
    private var setup: Bool { !model.downloads.isEmpty && (model.busy || model.issue != nil) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .leading) {
                Sky()
                if setup {
                    Text("MONGIL").font(.system(size: 31, weight: .black, design: .rounded))
                        .tracking(-1).padding(.leading, 36).padding(.top, 12)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("MONGIL").font(.system(size: 57, weight: .black, design: .rounded))
                            .tracking(-2).foregroundStyle(.white)
                        Text("STAR DIVE").tracking(7).font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(mint).padding(.top, -3).padding(.leading, 3)
                        Text("Unofficial Mac launcher").font(.system(size: 13, weight: .medium))
                            .foregroundStyle(secondaryText).padding(.top, 16).padding(.leading, 3)
                    }.padding(.leading, 34).padding(.top, 21)
                }
            }.frame(height: setup ? 104 : 228).clipped()
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 9) {
                    Circle().fill(model.issue != nil ? .orange : mint).frame(width: 8, height: 8)
                    Text(headline).font(.system(size: 20, weight: .semibold)).lineLimit(1)
                    Spacer()
                    if let space = installation.free {
                        Label("\(space) GB free", systemImage: "internaldrive")
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(secondaryText)
                    }
                }
                Text(explanation).font(.system(size: 14)).foregroundStyle(secondaryText)
                    .lineSpacing(3).lineLimit(3).frame(maxWidth: .infinity, minHeight: 42, alignment: .topLeading)
                if setup { DownloadList(items: model.downloads) }
                Spacer(minLength: 0)
                if model.busy {
                    HStack(spacing: 14) {
                        ProgressView().controlSize(.small)
                        if model.stage > 0 {
                            ProgressView(value: Double(model.stage), total: 6).tint(mint)
                            Text("\(model.stage) / 6").monospacedDigit()
                        } else { Text("Working…"); Spacer() }
                        Button("Activity") { model.showDetails = true }
                    }.frame(height: 42)
                } else {
                    HStack(spacing: 14) {
                        mainAction
                        if installation.state == "empty" || installation.state == "partial" {
                            Link("Review downloads", destination: URL(string: Controller.project + "#runtime-and-downloads")!)
                        }
                        if installation.hasData {
                            Button("Show data folder") { model.reveal() }.controlSize(.large)
                        }
                        Spacer()
                        if !model.log.isEmpty { Button("Activity") { model.showDetails = true }.buttonStyle(.link) }
                    }.frame(height: 42).disabled(model.blocked)
                }
            }.padding(.horizontal, 36).padding(.vertical, setup ? 18 : 26)
            Divider().overlay(Color.white.opacity(0.07))
            HStack(spacing: 14) {
                Text("v\(Controller.version)").monospacedDigit()
                Divider().frame(height: 13)
                Text("Wine 12.0-rc3  ·  DXMT 0.81  ·  DirectX 11")
                Spacer()
                if updates.checking && !model.busy {
                    ProgressView().controlSize(.small)
                    Text("Checking for updates…")
                }
                Menu {
                    Button("Refresh Status", action: model.refresh)
                        .disabled(model.blocked)
                    Button("Show Latest Report") { model.reveal(report: true) }
                        .disabled(installation.report == 0)
                    Button("Check Graphics") { model.start("--check-only") }
                        .disabled(model.blocked || installation.engine == 0)
                    Button("Open With Basic Launcher Graphics") { model.start("--basic-ui") }
                        .disabled(model.blocked || !installation.hasLauncher)
                    Button("Retry Netmarble Setup…", action: model.retry)
                        .disabled(model.blocked || installation.engine == 0)
                    Divider()
                    Link("Help and Requirements", destination: URL(string: Controller.project + "#readme")!)
                    Button("Check for Updates…") { updates.check() }
                        .disabled(model.blocked || updates.checking)
                    Toggle("Check for Launcher Updates on Launch", isOn: Binding(
                        get: { updates.automatic }, set: { updates.setAutomatic($0) }
                    )).disabled(model.blocked || updates.checking || !updates.available)
                    Link("GitHub Releases", destination: Controller.releases)
                    Divider()
                    Button("Uninstall…", role: .destructive, action: model.uninstall)
                        .disabled(model.blocked || !installation.hasData)
                } label: {
                    Label("Tools", systemImage: "gearshape")
                }.fixedSize()
            }.font(.system(size: 12)).foregroundStyle(secondaryText)
                .padding(.horizontal, 36).frame(height: 56)
        }
        .background(ink)
        .foregroundStyle(.white)
        .sheet(isPresented: $model.showDetails) { Activity(model: model) }
    }

    private var headline: String {
        if model.busy { return model.activity }
        if model.issue != nil { return "Needs attention" }
        switch installation.state {
        case "game": return "Game files found"
        case "launcher": return "Netmarble installed"
        case "partial": return "Finish setting up"
        case "empty": return "Ready to install"
        default: return "Checking installation…"
        }
    }

    private var explanation: String {
        if let issue = model.issue { return issue }
        if model.busy {
            if model.stage == 6 {
                return "Sign in and select MONGIL inside Netmarble. Keep this window open while playing. To end the session, exit Netmarble from its tray."
            }
            if let active = model.downloads.first(where: { $0.active }) {
                return active.description
            }
            return model.log.last ?? "Keep this window open. Progress will appear here."
        }
        if !model.activity.isEmpty && installation.state != "empty" { return model.activity }
        switch installation.state {
        case "game": return "Open Netmarble to check for patches and launch the game. Sign in only inside the official launcher."
        case "launcher": return "Choose MONGIL in Netmarble. Keep the default C: location so the game stays inside the managed folder."
        case "partial": return "Setup checks existing files before resuming. The separate Wine runtime includes unsigned code and runs with your Mac permissions."
        case "empty": return "Allow 50 GB plus room for patches. Setup downloads Wine, DXMT, Visual C++ and Netmarble. The separate Wine runtime includes unsigned code and runs with your Mac permissions."
        default: return "Looking in Application Support."
        }
    }

    @ViewBuilder private var mainAction: some View {
        if installation.state == "empty" {
            Button { model.start("--setup") } label: { Label("Start Setup", systemImage: "arrow.down.circle.fill") }
                .buttonStyle(PrimaryButton())
        } else if installation.hasLauncher {
            Button { model.start("--open") } label: { Label("Open Netmarble", systemImage: "play.fill") }
                .buttonStyle(PrimaryButton())
        } else if installation.state == "partial" {
            Button { model.start("--setup") } label: { Label("Finish Setup", systemImage: "arrow.right") }
                .buttonStyle(PrimaryButton())
        } else {
            Button("Refresh", action: model.refresh).buttonStyle(PrimaryButton())
        }
    }
}

private struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 15, weight: .semibold))
            .foregroundStyle(ink).padding(.horizontal, 23).frame(height: 42)
            .background(mint.opacity(configuration.isPressed ? 0.72 : 1), in: RoundedRectangle(cornerRadius: 11))
            .contentShape(Rectangle())
    }
}

private struct DownloadList: View {
    let items: [SetupDownload]
    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                HStack(spacing: 10) {
                    if item.active {
                        ProgressView().controlSize(.small).frame(width: 17)
                    } else {
                        Image(systemName: item.symbol).foregroundStyle(item.tint).frame(width: 17)
                    }
                    Text(item.name).fontWeight(.medium)
                    Spacer()
                    Text(item.caption).foregroundStyle(item.tint).monospacedDigit()
                }.frame(height: 27)
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 14).padding(.vertical, 6)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }
}

private extension SetupDownload {
    var tint: Color { failed ? .orange : complete ? mint : active ? .white : secondaryText }
    var symbol: String { failed ? "exclamationmark.triangle.fill" : complete ? "checkmark.circle.fill" : "circle" }
}

private struct Activity: View {
    @ObservedObject var model: Controller
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("Launcher activity").font(.title2.bold())
            if !model.downloads.isEmpty { DownloadList(items: model.downloads) }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(model.log.indices, id: \.self) { index in
                            Text(model.log[index]).id(index).font(.system(size: 12, design: .monospaced))
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                }
                .onAppear { if let last = model.log.indices.last { proxy.scrollTo(last) } }
                .onChange(of: model.log.count) { _, _ in
                    if let last = model.log.indices.last { proxy.scrollTo(last) }
                }
            }
            HStack {
                Text("Stored locally. No automatic uploads.").foregroundStyle(.secondary)
                Spacer()
                Button("Done") { model.showDetails = false }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width: 620, height: model.downloads.isEmpty ? 396 : 492)
    }
}

// The sky and compass are drawn entirely with SwiftUI paths.
private struct Sky: View {
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width * 0.754, y: size.height * 0.50)
            let bounds = CGRect(origin: .zero, size: size)
            context.fill(Path(bounds), with: .radialGradient(
                Gradient(colors: [Color(red: 0.04, green: 0.39, blue: 0.49), Color(red: 0.05, green: 0.16, blue: 0.28), ink]),
                center: center, startRadius: 10, endRadius: 512))
            for index in 1...198 {
                let x = CGFloat((index * 397) % 827)
                let y = CGFloat((index * index * 59) % 251)
                let r: CGFloat = index % 13 == 0 ? 1.35 : 0.67
                let point = CGRect(x: x, y: y, width: 2*r, height: 2*r)
                context.fill(Path(ellipseIn: point), with: .color(.white.opacity(x > 290 ? 0.59 : 0.14)))
            }
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: .degrees(-24))
            for (width, height) in [(286.0, 84.0), (393.0, 151.0), (560.0, 236.0)] {
                let orbit = CGRect(x: -width/2, y: -height/2, width: width, height: height)
                context.stroke(Path(ellipseIn: orbit), with: .color(mint.opacity(0.43)), lineWidth: 0.8)
            }
            context.fill(Path(ellipseIn: CGRect(x: 112, y: -67, width: 13, height: 13)), with: .color(.orange))
            context.fill(Path(ellipseIn: CGRect(x: -144, y: 2, width: 6, height: 6)), with: .color(.white))
            context.rotate(by: .degrees(24))
            var compass = Path()
            compass.move(to: CGPoint(x: 0, y: -86))
            for point in [CGPoint(x: 13, y: -16), CGPoint(x: 64, y: 0), CGPoint(x: 13, y: 16),
                          CGPoint(x: 0, y: 86), CGPoint(x: -13, y: 16), CGPoint(x: -64, y: 0),
                          CGPoint(x: -13, y: -16)] {
                compass.addLine(to: point)
            }
            compass.closeSubpath()
            context.fill(compass, with: .linearGradient(Gradient(colors: [.white, mint]),
                                                       startPoint: CGPoint(x: 0, y: -32), endPoint: CGPoint(x: 0, y: 76)))
        }
        .accessibilityHidden(true)
    }
}
