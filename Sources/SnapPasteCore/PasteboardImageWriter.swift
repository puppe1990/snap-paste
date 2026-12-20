import AppKit
import Foundation

public struct PasteboardImageWriter: ClipboardWriting {
  private let pasteboard: NSPasteboard

  public init(pasteboard: NSPasteboard = .general) {
    self.pasteboard = pasteboard
  }

  public func writeImagePNG(_ data: Data) -> Bool {
    pasteboard.clearContents()
    return pasteboard.setData(data, forType: .png)
  }
}
