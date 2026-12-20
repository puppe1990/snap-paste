import CoreGraphics
import Fakery
import Foundation
import SnapPasteCore
import Testing

private final class SpyCamera: PhotoCapturing {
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

private final class CancellingCamera: PhotoCapturing {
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

private final class SpyPipeline: ImagePreparing {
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

private final class SpyClipboard: ClipboardWriting {
  var result = true
  let events: EventLog
  private(set) var written: [Data] = []

  init(events: EventLog) {
    self.events = events
  }

  func writeImagePNG(_ data: Data) -> Bool {
    events.record("clipboard")
    written.append(data)
    return result
  }
}

private final class SpyPaste: PasteDispatching {
  var result = true
  let events: EventLog
  private(set) var calls = 0

  init(events: EventLog) {
    self.events = events
  }

  func dispatchPaste() -> Bool {
    events.record("paste")
    calls += 1
    return result
  }
}

@Suite("PhotoPasteFlow")
struct PhotoPasteFlowTests {
  private func makeImage() -> CGImage {
    makeCGImage(width: 1, height: 1, rgbaBytes: [10, 20, 30, 255])
  }

  @Test("happy path: capture, prepare, clipboard and paste in order")
  func happyPath() async throws {
    var rng = SeededRNG(seed: 123)
    let png = randomBytes(count: 32, using: &rng)
    let events = EventLog()
    let camera = SpyCamera(image: makeImage(), events: events)
    let pipeline = SpyPipeline(output: png, events: events)
    let clipboard = SpyClipboard(events: events)
    let paste = SpyPaste(events: events)
    let flow = PhotoPasteFlow(
      camera: camera, clipboard: clipboard, paste: paste, pipeline: pipeline)

    try await flow.captureAndPaste(mirrorHorizontally: true)

    #expect(events.entries == ["capture", "prepare", "clipboard", "paste"])
    #expect(pipeline.mirrorArguments == [true])
    #expect(clipboard.written == [png])
    #expect(paste.calls == 1)
  }

  @Test("mirror flag is forwarded to the pipeline")
  func mirrorFalse() async throws {
    let events = EventLog()
    let pipeline = SpyPipeline(output: Data([1, 2, 3]), events: events)
    let flow = PhotoPasteFlow(
      camera: SpyCamera(image: makeImage(), events: events),
      clipboard: SpyClipboard(events: events),
      paste: SpyPaste(events: events),
      pipeline: pipeline
    )
    try await flow.captureAndPaste(mirrorHorizontally: false)
    #expect(pipeline.mirrorArguments == [false])
  }

  @Test("camera failure propagates before touching clipboard or paste")
  func cameraFailure() async {
    let faker = Faker(locale: "en-US")
    let message = faker.lorem.sentence()
    let events = EventLog()
    let camera = SpyCamera(
      image: makeImage(), failure: TestFailure(message: message), events: events)
    let clipboard = SpyClipboard(events: events)
    let paste = SpyPaste(events: events)
    let flow = PhotoPasteFlow(
      camera: camera, clipboard: clipboard, paste: paste,
      pipeline: SpyPipeline(output: Data(), events: events))

    let error = await performExpectingError {
      try await flow.captureAndPaste(mirrorHorizontally: false)
    }

    #expect((error as? TestFailure)?.message == message)
    #expect(events.entries == ["capture"])
    #expect(clipboard.written.isEmpty)
    #expect(paste.calls == 0)
  }

  @Test("image preparation failure is wrapped with its reason")
  func preparationFailure() async {
    let faker = Faker(locale: "en-US")
    let reason = faker.lorem.sentence()
    let events = EventLog()
    let clipboard = SpyClipboard(events: events)
    let paste = SpyPaste(events: events)
    let flow = PhotoPasteFlow(
      camera: SpyCamera(image: makeImage(), events: events),
      clipboard: clipboard,
      paste: paste,
      pipeline: SpyPipeline(output: Data(), failure: TestFailure(message: reason), events: events)
    )

    let error = await performExpectingError {
      try await flow.captureAndPaste(mirrorHorizontally: true)
    }

    #expect(error as? PhotoPasteFailure == .imagePreparationFailed(reason: reason))
    #expect(events.entries == ["capture", "prepare"])
    #expect(clipboard.written.isEmpty)
    #expect(paste.calls == 0)
  }

  @Test("clipboard rejection includes byte count and skips paste")
  func clipboardFailure() async {
    var rng = SeededRNG(seed: 55)
    let png = randomBytes(count: 48, using: &rng)
    let events = EventLog()
    let clipboard = SpyClipboard(events: events)
    clipboard.result = false
    let paste = SpyPaste(events: events)
    let flow = PhotoPasteFlow(
      camera: SpyCamera(image: makeImage(), events: events),
      clipboard: clipboard,
      paste: paste,
      pipeline: SpyPipeline(output: png, events: events)
    )

    let error = await performExpectingError {
      try await flow.captureAndPaste(mirrorHorizontally: false)
    }

    #expect(error as? PhotoPasteFailure == .clipboardRejected(bytes: 48))
    #expect(events.entries == ["capture", "prepare", "clipboard"])
    #expect(clipboard.written == [png])
    #expect(paste.calls == 0)
  }

  @Test("paste failure reports pasteNotPermitted after writing the clipboard")
  func pasteFailure() async {
    let events = EventLog()
    let clipboard = SpyClipboard(events: events)
    let paste = SpyPaste(events: events)
    paste.result = false
    let flow = PhotoPasteFlow(
      camera: SpyCamera(image: makeImage(), events: events),
      clipboard: clipboard,
      paste: paste,
      pipeline: SpyPipeline(output: Data([9, 8, 7]), events: events)
    )

    let error = await performExpectingError {
      try await flow.captureAndPaste(mirrorHorizontally: false)
    }

    #expect(error as? PhotoPasteFailure == .pasteNotPermitted)
    #expect(events.entries == ["capture", "prepare", "clipboard", "paste"])
    #expect(clipboard.written.count == 1)
  }

  @Test("cancellation stops the flow before clipboard and paste")
  func cancellation() async {
    let events = EventLog()
    let clipboard = SpyClipboard(events: events)
    let paste = SpyPaste(events: events)
    let flow = PhotoPasteFlow(
      camera: CancellingCamera(image: makeImage(), events: events),
      clipboard: clipboard,
      paste: paste,
      pipeline: SpyPipeline(output: Data([1]), events: events)
    )

    let error = await performExpectingError {
      try await flow.captureAndPaste(mirrorHorizontally: false)
    }

    #expect(error is CancellationError)
    #expect(events.entries == ["capture"])
    #expect(clipboard.written.isEmpty)
    #expect(paste.calls == 0)
  }
}
