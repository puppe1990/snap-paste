import AppKit
import Fakery
import Foundation
import SnapPasteCore
import Testing

@Suite("PasteboardTextWriter")
struct PasteboardTextWriterTests {
  @Test("replaces existing contents and stores the path string")
  @MainActor
  func writesText() {
    let faker = Faker(locale: "en-US")
    let pasteboard = NSPasteboard(name: NSPasteboard.Name("snap-paste.tests.\(UUID().uuidString)"))
    defer { pasteboard.releaseGlobally() }
    pasteboard.clearContents()
    pasteboard.setString(faker.lorem.sentence(), forType: .string)

    let path = "/Users/\(faker.internet.username())/Downloads/SnapPaste/photo.png"
    let writer = PasteboardTextWriter(pasteboard: pasteboard)

    #expect(writer.writeText(path))
    #expect(pasteboard.string(forType: .string) == path)
    #expect(pasteboard.data(forType: .png) == nil)
  }
}
