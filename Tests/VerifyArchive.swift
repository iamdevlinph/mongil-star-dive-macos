import Foundation
import CryptoKit

let feed = URL(fileURLWithPath: CommandLine.arguments[1])
let archive = URL(fileURLWithPath: CommandLine.arguments[2])
let xml = try XMLDocument(contentsOf: feed, options: [.nodeLoadExternalEntitiesNever])
let files = try xml.nodes(forXPath: "/rss/channel/item/enclosure")
guard files.count == 1, let enclosure = files.first as? XMLElement,
      let value = enclosure.attribute(forLocalName: "edSignature", uri: "http://www.andymatuschak.org/xml-namespaces/sparkle")?.stringValue,
      let signature = Data(base64Encoded: value),
      let publicKey = ProcessInfo.processInfo.environment["SPARKLE_PUBLIC_KEY"].flatMap({ Data(base64Encoded: $0) })
else { print("Missing ZIP signature or public key."); exit(1) }

let key = try Curve25519.Signing.PublicKey(rawRepresentation: publicKey)
guard key.isValidSignature(signature, for: try Data(contentsOf: archive)) else {
    print("Invalid Sparkle signature for the downloaded launcher.")
    exit(1)
}
print("Verified ZIP against the original Sparkle public key before extraction.")
