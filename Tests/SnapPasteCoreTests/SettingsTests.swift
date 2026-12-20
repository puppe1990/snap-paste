import Carbon.HIToolbox
import Fakery
import Foundation
import SnapPasteCore
import Testing

@Suite("SnapPasteSettings")
struct SettingsTests {
  @Test("standard defaults")
  func standard() {
    let settings = SnapPasteSettings.standard
    #expect(settings.shortcut == KeyCombo.defaultShortcut)
    #expect(settings.cameraID == nil)
    #expect(settings.countdown == 1.0)
    #expect(settings.mirrorPhoto)
    #expect(settings.captureAction == .saveToDownloadsAndCopyPath)
  }

  @Test("capture actions expose the save-and-copy-path option first")
  func actionOrder() {
    #expect(CaptureAction.allCases.first == .saveToDownloadsAndCopyPath)
    #expect(CaptureAction.allCases == [.saveToDownloadsAndCopyPath, .copyImageAndPaste])
  }

  @Test("sanitize clamps countdown and rejects invalid shortcuts")
  func sanitize() {
    var settings = SnapPasteSettings.standard
    settings.countdown = -2
    #expect(settings.sanitized().countdown == 0)
    settings.countdown = 99
    #expect(settings.sanitized().countdown == 5)
    settings.countdown = .nan
    #expect(settings.sanitized().countdown == SnapPasteSettings.standard.countdown)
    settings.countdown = .infinity
    #expect(settings.sanitized().countdown == SnapPasteSettings.standard.countdown)
    settings.countdown = 2.5
    #expect(settings.sanitized().countdown == 2.5)

    settings.shortcut = KeyCombo(keyCode: UInt32(kVK_ANSI_A))
    #expect(settings.sanitized().shortcut == .defaultShortcut)

    settings.cameraID = "   "
    #expect(settings.sanitized().cameraID == nil)
    let cameraID = "camera-\(UUID().uuidString)"
    settings.cameraID = cameraID
    #expect(settings.sanitized().cameraID == cameraID)
  }

  @Test("seeded property: sanitized countdown always finite and within 0...5")
  func countdownProperty() {
    var rng = SeededRNG(seed: 2026)
    var settings = SnapPasteSettings.standard
    for _ in 0..<200 {
      switch Int.random(in: 0..<5, using: &rng) {
      case 0: settings.countdown = Double.random(in: -1000...1000, using: &rng)
      case 1: settings.countdown = .nan
      case 2: settings.countdown = .infinity
      case 3: settings.countdown = -.infinity
      default: settings.countdown = Double.random(in: 0...5, using: &rng)
      }
      let sanitized = settings.sanitized()
      #expect(sanitized.countdown >= 0 && sanitized.countdown <= 5)
      #expect(sanitized.countdown.isFinite)
    }
  }

  @Test("store round-trips settings through UserDefaults with faker fixture")
  func storeRoundTrip() {
    let faker = Faker(locale: "en-US")
    let suiteName = "snap-paste.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let store = SettingsStore(
      defaults: defaults, storageKey: "settings.\(faker.internet.username())")
    #expect(store.load() == .standard)

    let custom = SnapPasteSettings(
      shortcut: KeyCombo(keyCode: UInt32(kVK_ANSI_P), command: true, option: true),
      cameraID: "cam-\(faker.internet.username())",
      countdown: 0.5,
      mirrorPhoto: false,
      captureAction: .copyImageAndPaste
    )
    store.save(custom)
    #expect(store.load() == custom)

    var wild = custom
    wild.countdown = 42
    store.save(wild)
    #expect(store.load().countdown == 5)
    #expect(store.load().captureAction == .copyImageAndPaste)
  }

  @Test("legacy payload without captureAction keeps settings and defaults to save mode")
  func legacyPayload() throws {
    let suiteName = "snap-paste.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let key = "legacy.\(UUID().uuidString)"
    let legacy = """
      {"shortcut":{"keyCode":35,"command":true,"option":false,"control":true,"shift":false},\
      "cameraID":"cam-legacy","countdown":2.5,"mirrorPhoto":false}
      """
    defaults.set(Data(legacy.utf8), forKey: key)
    let store = SettingsStore(defaults: defaults, storageKey: key)

    let loaded = store.load()

    #expect(
      loaded.shortcut
        == KeyCombo(keyCode: UInt32(kVK_ANSI_P), command: true, control: true))
    #expect(loaded.cameraID == "cam-legacy")
    #expect(loaded.countdown == 2.5)
    #expect(!loaded.mirrorPhoto)
    #expect(loaded.captureAction == .saveToDownloadsAndCopyPath)
  }

  @Test("unknown captureAction falls back to save mode without dropping other fields")
  func unknownCaptureAction() {
    let suiteName = "snap-paste.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let key = "unknown.\(UUID().uuidString)"
    let payload = """
      {"shortcut":{"keyCode":8,"command":true,"option":true,"control":false,"shift":false},\
      "countdown":1.5,"mirrorPhoto":true,"captureAction":"futureMode"}
      """
    defaults.set(Data(payload.utf8), forKey: key)
    let store = SettingsStore(defaults: defaults, storageKey: key)

    let loaded = store.load()

    #expect(loaded.countdown == 1.5)
    #expect(loaded.captureAction == .saveToDownloadsAndCopyPath)
  }

  @Test("corrupt stored payload falls back to standard defaults")
  func corruptPayload() {
    let suiteName = "snap-paste.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let key = "corrupt.\(UUID().uuidString)"
    defaults.set(Data("not-json".utf8), forKey: key)
    let store = SettingsStore(defaults: defaults, storageKey: key)
    #expect(store.load() == .standard)
  }
}
