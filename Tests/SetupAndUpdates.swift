import Foundation

@main
struct Checks {
    static func main() throws {
        let ids = SetupDownload.all.map(\.id)
        precondition(ids == ["wine", "x86", "x64", "netmarble"])
        for id in ids {
            let part = SetupDownload(event: "@download\t\(id)\tdownloading\t5000000")!
            precondition(part.active && !part.complete && part.caption.contains("5"))
            precondition(SetupDownload(event: "@download\t\(id)\tchecking\t9000000")!.active)
            precondition(SetupDownload(event: "@download\t\(id)\tfailed\t0")!.failed)
            for state in ["installed", "downloaded", "cached"] {
                let item = SetupDownload(event: "@download\t\(id)\t\(state)\t12000000")!
                precondition(item.complete && !item.active && !item.failed)
            }
        }
        for line in ["", "@download\tother\tdownloaded\t0", "@download\twine\tdownloaded\t-1", "@download\tx64\tinvalid\t1"] {
            precondition(SetupDownload(event: line) == nil)
        }
        let current = "https://github.com/iamdevlinph/mongil-star-dive-macos/releases"
        precondition(UpdatePolicy.feed == current + "/latest/download/appcast.xml")
        let zip = current + "/download/v1.4.3/Mongil-Launcher-1.4.3.zip"
        precondition(UpdatePolicy.accepts(URL(string: zip), version: "1.4.3"))
        for bad in [zip + "?token=abc", zip + "#other", zip.replacingOccurrences(of: "iamdevlinph", with: "another"),
                    zip.replacingOccurrences(of: "https:", with: "http:"),
                    zip.replacingOccurrences(of: "Mongil-Launcher", with: "Netmarble"),
                    zip.replacingOccurrences(of: "v1.4.3", with: "v1.4.2")] {
            precondition(!UpdatePolicy.accepts(URL(string: bad), version: "1.4.3"))
        }
        for version in ["", "1..2", "1.2", "1.a.3", "1.2.3.4", "1.2.3/other"] {
            precondition(!UpdatePolicy.accepts(URL(string: zip.replacingOccurrences(of: "1.4.3", with: version)), version: version))
        }
        print("Per-item progress and public launcher update policy passed.")
    }
}
