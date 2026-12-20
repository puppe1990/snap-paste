import CoreGraphics
import Foundation

public protocol PhotoFileWriting {
  func writePNG(_ data: Data) throws -> URL
}

public protocol TextClipboardWriting {
  func writeText(_ text: String) -> Bool
}

public enum PhotoSaveFailure: Error, Equatable, LocalizedError {
  case imagePreparationFailed(reason: String)
  case fileWriteFailed(reason: String)
  case pathCopyFailed(path: String)

  public var errorDescription: String? {
    switch self {
    case .imagePreparationFailed(let reason):
      return "Couldn't prepare the photo for saving: \(reason)"
    case .fileWriteFailed(let reason):
      return "Couldn't save the photo: \(reason)"
    case .pathCopyFailed(let path):
      return
        "The photo was saved to \(path), but the clipboard rejected its path. Copy it manually."
    }
  }
}

public struct PhotoSaveFlow {
  private let camera: PhotoCapturing
  private let pipeline: ImagePreparing
  private let fileWriter: PhotoFileWriting
  private let clipboard: TextClipboardWriting

  public init(
    camera: PhotoCapturing,
    pipeline: ImagePreparing = ImagePipeline(),
    fileWriter: PhotoFileWriting,
    clipboard: TextClipboardWriting
  ) {
    self.camera = camera
    self.pipeline = pipeline
    self.fileWriter = fileWriter
    self.clipboard = clipboard
  }

  @discardableResult
  public func captureAndSave(mirrorHorizontally: Bool) async throws -> URL {
    try Task.checkCancellation()
    let image = try await camera.capturePhoto()
    try Task.checkCancellation()
    let png: Data
    do {
      png = try pipeline.clipboardPNG(from: image, mirrorHorizontally: mirrorHorizontally)
    } catch {
      throw PhotoSaveFailure.imagePreparationFailed(reason: error.localizedDescription)
    }
    try Task.checkCancellation()
    let fileURL: URL
    do {
      fileURL = try fileWriter.writePNG(png)
    } catch {
      throw PhotoSaveFailure.fileWriteFailed(reason: error.localizedDescription)
    }
    try Task.checkCancellation()
    guard clipboard.writeText(fileURL.path) else {
      throw PhotoSaveFailure.pathCopyFailed(path: fileURL.path)
    }
    return fileURL
  }
}
