import Foundation
import CryptoKit

let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let version = CommandLine.arguments[2]
let filename = "TC-Sync-\(version)-macOS.zip"
let zip = try Data(contentsOf: directory.appendingPathComponent(filename))
let feed = try XMLDocument(contentsOf: directory.appendingPathComponent("appcast.xml"), options: [])
let keyText = try String(contentsOfFile: "Resources/update-public-key.txt", encoding: .utf8)
guard let repository = ProcessInfo.processInfo.environment["GITHUB_REPOSITORY"],
      try feed.nodes(forXPath: "/rss/channel/item").count == 1,
      try feed.nodes(forXPath: "/rss/channel/item/*[local-name()='version']").first?.stringValue == version,
      let enclosure = try feed.nodes(forXPath: "/rss/channel/item/enclosure").first as? XMLElement,
      enclosure.attribute(forName: "url")?.stringValue == "https://github.com/\(repository)/releases/download/v\(version)/\(filename)",
      enclosure.attribute(forName: "length")?.stringValue == String(zip.count),
      let signatureText = enclosure.attribute(forLocalName: "edSignature", uri: "http://www.andymatuschak.org/xml-namespaces/sparkle")?.stringValue,
      let signature = Data(base64Encoded: signatureText),
      let key = Data(base64Encoded: keyText.trimmingCharacters(in: .whitespacesAndNewlines)),
      try Curve25519.Signing.PublicKey(rawRepresentation: key).isValidSignature(signature, for: zip)
else {
    throw NSError(domain: "Flux ou signature Sparkle invalide", code: 1)
}
