import Foundation

enum UpdatePolicy {
    static let project = "https://github.com/iamdevlinph/mongil-star-dive-macos"
    static let feed = project + "/releases/latest/download/appcast.xml"

    static func accepts(_ url: URL?, version: String) -> Bool {
        let fields = version.split(separator: ".", omittingEmptySubsequences: false)
        guard fields.count == 3, fields.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } })
        else { return false }
        return url?.absoluteString == "\(project)/releases/download/v\(version)/Mongil-Launcher-\(version).zip"
    }
}
