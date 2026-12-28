import Foundation

// A private GitHub browser session cannot be assumed by the updater. Resolve numeric
// asset IDs ourselves and only authorize URLs built from this fixed API base.
struct PrivateRelease {
    static let repo = "iamdevlinph/mongil-star-dive-macos"
    static let api = "https://api.github.com/repos/\(repo)/releases"
    let feed: URL
    let archive: URL
    let enclosure: URL

    private struct Release: Decodable {
        struct Asset: Decodable { let id: Int64; let name: String; let state: String }
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }

    init(metadata: Data) throws {
        let release = try JSONDecoder().decode(Release.self, from: metadata)
        let tag = release.tag_name
        guard !release.draft, !release.prerelease,
              tag.range(of: #"^v[0-9]+\.[0-9]+\.[0-9]+\z"#, options: .regularExpression) != nil
        else { throw URLError(.badServerResponse) }
        let name = "Mongil-Launcher-\(tag.dropFirst()).zip"
        func asset(_ filename: String) throws -> URL {
            let matches = release.assets.filter { $0.name == filename && $0.state == "uploaded" && $0.id > 0 }
            guard matches.count == 1, let id = matches.first?.id,
                  let url = URL(string: "\(Self.api)/assets/\(id)") else { throw URLError(.fileDoesNotExist) }
            return url
        }
        feed = try asset("appcast.xml")
        archive = try asset(name)
        enclosure = URL(string: "https://github.com/\(Self.repo)/releases/download/\(tag)/\(name)")!
    }

    // The update URL in the signed feed must match this release. Never attach
    // a credential to any URL supplied directly by a feed.
    func prepare(_ request: NSMutableURLRequest, token: String) {
        guard request.url?.absoluteString == enclosure.absoluteString else {
            request.setValue(nil, forHTTPHeaderField: "Authorization")
            request.url = URL(string: "https://invalid.invalid/unexpected-update")
            return
        }
        request.url = archive
        request.setValue("application/octet-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
    }

    static func latest(token: String) async throws -> PrivateRelease {
        let session = URLSession(configuration: .ephemeral, delegate: NoRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: URL(string: api + "/latest")!, timeoutInterval: 15)
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.userAuthenticationRequired) }
        return try PrivateRelease(metadata: data)
    }

    private final class NoRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}

// Sparkle sets Accept to application/rss+xml for appcasts. GitHub's release
// API returns JSON for that header. Hand Sparkle the exact signed bytes we
// fetched with the private asset media type. Keep authorization off the feed.
final class SignedFeed {
    let release: PrivateRelease
    let url: URL
    private let token: String

    init(token: String) async throws {
        self.token = token
        let current = try await PrivateRelease.latest(token: token)
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: current.feed, timeoutInterval: 20)
        request.setValue("application/octet-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 2_000_000,
              data.prefix(4096).range(of: Data("<rss".utf8)) != nil else { throw URLError(.cannotParseResponse) }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("Mongil-\(UUID().uuidString).xml")
        try data.write(to: file, options: .withoutOverwriting)
        url = file
        release = current
    }

    func prepare(_ request: NSMutableURLRequest) { release.prepare(request, token: token) }

    deinit { try? FileManager.default.removeItem(at: url) }
}
