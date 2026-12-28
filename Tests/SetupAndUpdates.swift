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
        let metadata = """
        {"tag_name":"v1.4.3","draft":false,"prerelease":false,
         "assets":[{"id":121,"name":"appcast.xml","state":"uploaded","url":"https://example.com/fake"},
                   {"id":122,"name":"Mongil-Launcher-1.4.3.zip","state":"uploaded"},
                   {"id":123,"name":"Netmarble.zip","state":"uploaded"}]}
        """
        let r = try PrivateRelease(metadata: Data(metadata.utf8))
        precondition(r.feed.absoluteString == "https://api.github.com/repos/iamdevlinph/mongil-star-dive-macos/releases/assets/121")
        let mutable = NSMutableURLRequest(url: r.enclosure)
        mutable.setValue("test", forHTTPHeaderField: "Authorization")
        r.prepare(mutable, token: "fixture")
        precondition(mutable.url?.absoluteString == PrivateRelease.api + "/assets/122")
        precondition(mutable.value(forHTTPHeaderField: "Authorization") == "Bearer fixture")
        precondition(mutable.value(forHTTPHeaderField: "Accept") == "application/octet-stream")
        mutable.url = URL(string: "https://example.com/wrong.zip")
        r.prepare(mutable, token: "fixture")
        precondition(mutable.value(forHTTPHeaderField: "Authorization") == nil)
        for (old, bad) in [("v1.4.3","no"), ("false","true"), ("appcast.xml","appcast.json"),
                           ("uploaded","new"), ("Mongil-Launcher-","Other-"), ("121","-1")] {
            let bytes = Data(metadata.replacingOccurrences(of: old, with: bad).utf8)
            precondition((try? PrivateRelease(metadata: bytes)) == nil)
        }
        print("Per-item progress, private release selection and credential scoping passed.")
    }
}
