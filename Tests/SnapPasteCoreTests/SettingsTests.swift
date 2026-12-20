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
      mirrorPhoto: false
    )
    store.save(custom)
    #expect(store.load() == custom)

    var wild = custom
    wild.countdown = 42
    store.save(wild)
    #expect(store.load().countdown == 5)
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
