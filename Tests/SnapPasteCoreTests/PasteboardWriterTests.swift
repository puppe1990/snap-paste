import AppKit
import Fakery
import Foundation
import SnapPasteCore
import Testing

@Suite("PasteboardImageWriter")
struct PasteboardWriterTests {
  @Test("replaces existing contents and stores PNG data")
  @MainActor
  func writesPNG() {
    let faker = Faker(locale: "en-US")
    let pasteboard = NSPasteboard(name: NSPasteboard.Name("snap-paste.tests.\(UUID().uuidString)"))
    defer { pasteboard.releaseGlobally() }
    pasteboard.clearContents()
    pasteboard.setString(faker.lorem.word(), forType: .string)

    var rng = SeededRNG(seed: 9)
    let payload = randomBytes(count: 64, using: &rng)
    let writer = PasteboardImageWriter(pasteboard: pasteboard)

    #expect(writer.writeImagePNG(payload))
    #expect(pasteboard.string(forType: .string) == nil)
    #expect(pasteboard.data(forType: .png) == payload)
  }
}
