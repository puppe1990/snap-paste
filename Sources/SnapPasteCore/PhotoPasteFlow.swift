import CoreGraphics
import Foundation

public protocol PhotoCapturing {
  func capturePhoto() async throws -> CGImage
}

public protocol ClipboardWriting {
  func writeImagePNG(_ data: Data) -> Bool
}

public protocol PasteDispatching {
  func dispatchPaste() -> Bool
}

public enum PhotoPasteFailure: Error, Equatable, LocalizedError {
  case imagePreparationFailed(reason: String)
  case clipboardRejected(bytes: Int)
  case pasteNotPermitted

  public var errorDescription: String? {
    switch self {
    case .imagePreparationFailed(let reason):
      return "Couldn't prepare the photo for pasting: \(reason)"
    case .clipboardRejected(let bytes):
      return "Couldn't write the \(bytes)-byte photo to the clipboard."
    case .pasteNotPermitted:
      return
        "The photo is on your clipboard, but macOS blocked the automatic paste. Allow SnapPaste in System Settings → Privacy & Security → Accessibility, then try again."
    }
  }
}

public struct PhotoPasteFlow {
  private let camera: PhotoCapturing
  private let clipboard: ClipboardWriting
  private let paste: PasteDispatching
  private let pipeline: ImagePreparing

  public init(
    camera: PhotoCapturing,
    clipboard: ClipboardWriting,
    paste: PasteDispatching,
    pipeline: ImagePreparing = ImagePipeline()
  ) {
    self.camera = camera
    self.clipboard = clipboard
    self.paste = paste
    self.pipeline = pipeline
  }

  public func captureAndPaste(mirrorHorizontally: Bool) async throws {
    try Task.checkCancellation()
    let image = try await camera.capturePhoto()
    try Task.checkCancellation()
    let png: Data
    do {
      png = try pipeline.clipboardPNG(from: image, mirrorHorizontally: mirrorHorizontally)
    } catch {
      throw PhotoPasteFailure.imagePreparationFailed(reason: error.localizedDescription)
    }
    try Task.checkCancellation()
    guard clipboard.writeImagePNG(png) else {
      throw PhotoPasteFailure.clipboardRejected(bytes: png.count)
    }
    try Task.checkCancellation()
    guard paste.dispatchPaste() else {
      throw PhotoPasteFailure.pasteNotPermitted
    }
  }
}
