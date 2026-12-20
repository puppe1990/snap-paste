import Foundation

public enum PhotoFileError: Error, Equatable, LocalizedError {
  case directoryCreationFailed(path: String, reason: String)
  case writeFailed(path: String, reason: String)

  public var errorDescription: String? {
    switch self {
    case .directoryCreationFailed(let path, let reason):
      return "Couldn't create the photo folder at \(path): \(reason)"
    case .writeFailed(let path, let reason):
      return "Couldn't write the photo to \(path): \(reason)"
    }
  }
}

public struct DownloadsPhotoWriter: PhotoFileWriting {
  public static let folderName = "SnapPaste"

  private let directory: URL
  private let fileManager: FileManager
  private let now: () -> Date

  public init(
    downloadsDirectory: URL? = nil,
    fileManager: FileManager = .default,
    now: @escaping () -> Date = Date.init
  ) {
    let downloads =
      downloadsDirectory
      ?? fileManager.urls(for: .downloadsDirectory, in: .userDomainMask).first
      ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent(
        "Downloads", isDirectory: true)
    self.directory = downloads.appendingPathComponent(Self.folderName, isDirectory: true)
    self.fileManager = fileManager
    self.now = now
  }

  public var targetDirectory: URL { directory }

  public func writePNG(_ data: Data) throws -> URL {
    do {
      try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    } catch {
      throw PhotoFileError.directoryCreationFailed(
        path: directory.path, reason: error.localizedDescription)
    }
    let timestamp = Self.timestamp(from: now())
    var candidate = directory.appendingPathComponent("SnapPaste-\(timestamp).png")
    var suffix = 2
    while fileManager.fileExists(atPath: candidate.path) {
      candidate = directory.appendingPathComponent("SnapPaste-\(timestamp)-\(suffix).png")
      suffix += 1
    }
    do {
      try data.write(to: candidate, options: .atomic)
    } catch {
      throw PhotoFileError.writeFailed(
        path: candidate.path, reason: error.localizedDescription)
    }
    return candidate
  }

  private static func timestamp(from date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd-HHmmss"
    return formatter.string(from: date)
  }
}
