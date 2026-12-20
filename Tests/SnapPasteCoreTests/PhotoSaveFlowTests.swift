import CoreGraphics
import Fakery
import Foundation
import SnapPasteCore
import Testing

private final class SpySaveCamera: PhotoCapturing {
  let image: CGImage
  let failure: Error?
  let events: EventLog

  init(image: CGImage, failure: Error? = nil, events: EventLog) {
    self.image = image
    self.failure = failure
    self.events = events
  }

  func capturePhoto() async throws -> CGImage {
    events.record("capture")
    if let failure { throw failure }
    return image
  }
}

private final class CancellingSaveCamera: PhotoCapturing {
  let image: CGImage
  let events: EventLog

  init(image: CGImage, events: EventLog) {
    self.image = image
    self.events = events
  }

  func capturePhoto() async throws -> CGImage {
    events.record("capture")
    withUnsafeCurrentTask { $0?.cancel() }
    return image
  }
}

private final class SpySavePipeline: ImagePreparing {
  let output: Data
  let failure: Error?
  let events: EventLog
  private(set) var mirrorArguments: [Bool] = []

  init(output: Data, failure: Error? = nil, events: EventLog) {
    self.output = output
    self.failure = failure
    self.events = events
  }

  func clipboardPNG(from image: CGImage, mirrorHorizontally: Bool) throws -> Data {
    events.record("prepare")
    mirrorArguments.append(mirrorHorizontally)
    if let failure { throw failure }
    return output
  }
}

private final class SpyFileWriter: PhotoFileWriting {
  let url: URL
  let failure: Error?
  let events: EventLog
  private(set) var written: [Data] = []

  init(url: URL, failure: Error? = nil, events: EventLog) {
    self.url = url
    self.failure = failure
    self.events = events
  }

  func writePNG(_ data: Data) throws -> URL {
    events.record("write")
    written.append(data)
    if let failure { throw failure }
    return url
  }
}

private final class SpyTextClipboard: TextClipboardWriting {
  var result = true
  let events: EventLog
  private(set) var written: [String] = []

  init(events: EventLog) {
    self.events = events
  }

  func writeText(_ text: String) -> Bool {
    events.record("clipboard")
    written.append(text)
    return result
  }
}

@Suite("PhotoSaveFlow")
struct PhotoSaveFlowTests {
  private func makeImage() -> CGImage {
    makeCGImage(width: 1, height: 1, rgbaBytes: [10, 20, 30, 255])
  }

  private func makeURL() -> URL {
    FileManager.default.temporaryDirectory
      .appendingPathComponent("SnapPaste-\(UUID().uuidString).png")
  }

  @Test("happy path: capture, prepare, write file, copy path in order")
  func happyPath() async throws {
    var rng = SeededRNG(seed: 321)
    let png = randomBytes(count: 40, using: &rng)
    let events = EventLog()
    let url = makeURL()
    let pipeline = SpySavePipeline(output: png, events: events)
    let writer = SpyFileWriter(url: url, events: events)
    let clipboard = SpyTextClipboard(events: events)
    let flow = PhotoSaveFlow(
      camera: SpySaveCamera(image: makeImage(), events: events),
      pipeline: pipeline,
      fileWriter: writer,
      clipboard: clipboard
    )

    let savedURL = try await flow.captureAndSave(mirrorHorizontally: true)

    #expect(savedURL == url)
    #expect(events.entries == ["capture", "prepare", "write", "clipboard"])
    #expect(pipeline.mirrorArguments == [true])
    #expect(writer.written == [png])
    #expect(clipboard.written == [url.path])
  }

  @Test("mirror flag is forwarded to the pipeline")
  func mirrorFalse() async throws {
    let events = EventLog()
    let pipeline = SpySavePipeline(output: Data([1, 2, 3]), events: events)
    let flow = PhotoSaveFlow(
      camera: SpySaveCamera(image: makeImage(), events: events),
      pipeline: pipeline,
      fileWriter: SpyFileWriter(url: makeURL(), events: events),
      clipboard: SpyTextClipboard(events: events)
    )
    try await flow.captureAndSave(mirrorHorizontally: false)
    #expect(pipeline.mirrorArguments == [false])
  }

  @Test("camera failure propagates before writing or copying")
  func cameraFailure() async {
    let faker = Faker(locale: "en-US")
    let message = faker.lorem.sentence()
    let events = EventLog()
    let writer = SpyFileWriter(url: makeURL(), events: events)
    let clipboard = SpyTextClipboard(events: events)
    let flow = PhotoSaveFlow(
      camera: SpySaveCamera(
        image: makeImage(), failure: TestFailure(message: message), events: events),
      pipeline: SpySavePipeline(output: Data(), events: events),
      fileWriter: writer,
      clipboard: clipboard
    )

    let error = await performExpectingError {
      try await flow.captureAndSave(mirrorHorizontally: false)
    }

    #expect((error as? TestFailure)?.message == message)
    #expect(events.entries == ["capture"])
    #expect(writer.written.isEmpty)
    #expect(clipboard.written.isEmpty)
  }

  @Test("image preparation failure is wrapped with its reason")
  func preparationFailure() async {
    let faker = Faker(locale: "en-US")
    let reason = faker.lorem.sentence()
    let events = EventLog()
    let writer = SpyFileWriter(url: makeURL(), events: events)
    let clipboard = SpyTextClipboard(events: events)
    let flow = PhotoSaveFlow(
      camera: SpySaveCamera(image: makeImage(), events: events),
      pipeline: SpySavePipeline(
        output: Data(), failure: TestFailure(message: reason), events: events),
      fileWriter: writer,
      clipboard: clipboard
    )

    let error = await performExpectingError {
      try await flow.captureAndSave(mirrorHorizontally: true)
    }

    #expect(error as? PhotoSaveFailure == .imagePreparationFailed(reason: reason))
    #expect(events.entries == ["capture", "prepare"])
    #expect(writer.written.isEmpty)
    #expect(clipboard.written.isEmpty)
  }

  @Test("file write failure is wrapped and skips copying the path")
  func fileWriteFailure() async {
    let faker = Faker(locale: "en-US")
    let reason = faker.lorem.sentence()
    let events = EventLog()
    let clipboard = SpyTextClipboard(events: events)
    let flow = PhotoSaveFlow(
      camera: SpySaveCamera(image: makeImage(), events: events),
      pipeline: SpySavePipeline(output: Data([4, 5]), events: events),
      fileWriter: SpyFileWriter(
        url: makeURL(), failure: TestFailure(message: reason), events: events),
      clipboard: clipboard
    )

    let error = await performExpectingError {
      try await flow.captureAndSave(mirrorHorizontally: false)
    }

    #expect(error as? PhotoSaveFailure == .fileWriteFailed(reason: reason))
    #expect(events.entries == ["capture", "prepare", "write"])
    #expect(clipboard.written.isEmpty)
  }

  @Test("clipboard rejection reports the saved path")
  func clipboardFailure() async {
    let events = EventLog()
    let url = makeURL()
    let clipboard = SpyTextClipboard(events: events)
    clipboard.result = false
    let flow = PhotoSaveFlow(
      camera: SpySaveCamera(image: makeImage(), events: events),
      pipeline: SpySavePipeline(output: Data([9, 8, 7]), events: events),
      fileWriter: SpyFileWriter(url: url, events: events),
      clipboard: clipboard
    )

    let error = await performExpectingError {
      try await flow.captureAndSave(mirrorHorizontally: false)
    }

    #expect(error as? PhotoSaveFailure == .pathCopyFailed(path: url.path))
    #expect(events.entries == ["capture", "prepare", "write", "clipboard"])
    #expect(clipboard.written == [url.path])
  }

  @Test("cancellation stops the flow before writing or copying")
  func cancellation() async {
    let events = EventLog()
    let writer = SpyFileWriter(url: makeURL(), events: events)
    let clipboard = SpyTextClipboard(events: events)
    let flow = PhotoSaveFlow(
      camera: CancellingSaveCamera(image: makeImage(), events: events),
      pipeline: SpySavePipeline(output: Data([1]), events: events),
      fileWriter: writer,
      clipboard: clipboard
    )

    let error = await performExpectingError {
      try await flow.captureAndSave(mirrorHorizontally: false)
    }

    #expect(error is CancellationError)
    #expect(events.entries == ["capture"])
    #expect(writer.written.isEmpty)
    #expect(clipboard.written.isEmpty)
  }
}
