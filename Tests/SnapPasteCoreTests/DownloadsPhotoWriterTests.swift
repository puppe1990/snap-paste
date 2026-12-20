import Foundation
import SnapPasteCore
import Testing

@Suite("DownloadsPhotoWriter")
struct DownloadsPhotoWriterTests {
  private func makeDownloadsRoot() -> URL {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("snap-paste-writer-\(UUID().uuidString)", isDirectory: true)
  }

  private func expectedTimestamp(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd-HHmmss"
    return formatter.string(from: date)
  }

  @Test("writes the PNG into a SnapPaste folder inside Downloads")
  func writesIntoOwnFolder() throws {
    let root = makeDownloadsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let writer = DownloadsPhotoWriter(downloadsDirectory: root, now: { date })
    var rng = SeededRNG(seed: 77)
    let payload = randomBytes(count: 96, using: &rng)

    let url = try writer.writePNG(payload)

    let folder = root.appendingPathComponent("SnapPaste", isDirectory: true)
    #expect(writer.targetDirectory == folder)
    #expect(url.deletingLastPathComponent() == folder)
    #expect(url.lastPathComponent == "SnapPaste-\(expectedTimestamp(date)).png")
    #expect(try Data(contentsOf: url) == payload)
  }

  @Test("same-second collisions get numbered suffixes without overwriting")
  func collisionSuffixes() throws {
    let root = makeDownloadsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let writer = DownloadsPhotoWriter(downloadsDirectory: root, now: { date })
    var rng = SeededRNG(seed: 88)
    let first = randomBytes(count: 32, using: &rng)
    let second = randomBytes(count: 48, using: &rng)
    let third = randomBytes(count: 64, using: &rng)

    let firstURL = try writer.writePNG(first)
    let secondURL = try writer.writePNG(second)
    let thirdURL = try writer.writePNG(third)

    let timestamp = expectedTimestamp(date)
    #expect(firstURL.lastPathComponent == "SnapPaste-\(timestamp).png")
    #expect(secondURL.lastPathComponent == "SnapPaste-\(timestamp)-2.png")
    #expect(thirdURL.lastPathComponent == "SnapPaste-\(timestamp)-3.png")
    #expect(try Data(contentsOf: firstURL) == first)
    #expect(try Data(contentsOf: secondURL) == second)
    #expect(try Data(contentsOf: thirdURL) == third)
  }

  @Test("reports directory creation failures with the offending path")
  func directoryCreationFailure() throws {
    let root = makeDownloadsRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let blocker = root.appendingPathComponent("not-a-folder")
    try FileManager.default.createDirectory(
      at: root, withIntermediateDirectories: true)
    try Data([1]).write(to: blocker)
    let writer = DownloadsPhotoWriter(downloadsDirectory: blocker)

    do {
      _ = try writer.writePNG(Data([1, 2, 3]))
      Issue.record("Expected writePNG to throw when the photo folder can't be created")
    } catch let error as PhotoFileError {
      guard case .directoryCreationFailed(let path, let reason) = error else {
        Issue.record("Expected directoryCreationFailed, got \(error)")
        return
      }
      #expect(path == blocker.appendingPathComponent("SnapPaste").path)
      #expect(!reason.isEmpty)
    } catch {
      Issue.record("Expected PhotoFileError, got \(error)")
    }
  }

  @Test("default target is the user's Downloads/SnapPaste")
  func defaultTarget() {
    let writer = DownloadsPhotoWriter()
    #expect(writer.targetDirectory.lastPathComponent == "SnapPaste")
    #expect(writer.targetDirectory.deletingLastPathComponent().lastPathComponent == "Downloads")
  }
}
