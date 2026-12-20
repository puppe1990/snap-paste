import Fakery
import Foundation
import SnapPasteCore
import Testing

@Suite("CameraSelection")
struct CameraSelectionTests {
  @Test("preferred camera wins even when an external device comes first")
  func preferredWins() {
    let devices = [
      CameraDeviceInfo(id: "ext-1", name: "External Cam", isBuiltIn: false),
      CameraDeviceInfo(id: "built-in", name: "FaceTime HD", isBuiltIn: true),
    ]
    let picked = CameraSelection.pick(from: devices, preferredID: "ext-1")
    #expect(picked == devices[0])
  }

  @Test("built-in camera is chosen when preferred is missing")
  func builtInFallback() {
    let devices = [
      CameraDeviceInfo(id: "ext-1", name: "External Cam", isBuiltIn: false),
      CameraDeviceInfo(id: "built-in", name: "FaceTime HD", isBuiltIn: true),
    ]
    #expect(CameraSelection.pick(from: devices, preferredID: "gone") == devices[1])
    #expect(CameraSelection.pick(from: devices, preferredID: nil) == devices[1])
  }

  @Test("first device is final fallback and an empty list has none")
  func finalFallback() {
    let devices = [
      CameraDeviceInfo(id: "ext-1", name: "External Cam", isBuiltIn: false),
      CameraDeviceInfo(id: "ext-2", name: "Another Cam", isBuiltIn: false),
    ]
    #expect(CameraSelection.pick(from: devices, preferredID: nil) == devices[0])
    #expect(CameraSelection.pick(from: [], preferredID: "anything") == nil)
  }

  @Test("seeded property: selection invariants hold over 100 faker-generated camera lists")
  func seededProperty() {
    let faker = Faker(locale: "en-US")
    var rng = SeededRNG(seed: 777)
    for _ in 0..<100 {
      let count = Int.random(in: 0...6, using: &rng)
      var devices: [CameraDeviceInfo] = []
      for index in 0..<count {
        devices.append(
          CameraDeviceInfo(
            id: "cam-\(faker.internet.username())-\(index)-\(UUID().uuidString.prefix(4))",
            name: faker.app.name(),
            isBuiltIn: Bool.random(using: &rng)
          ))
      }
      let preferredID: String? =
        Bool.random(using: &rng)
        ? devices.randomElement(using: &rng)?.id
        : "missing-\(faker.internet.domainWord())"
      let picked = CameraSelection.pick(from: devices, preferredID: preferredID)
      if devices.isEmpty {
        #expect(picked == nil)
        continue
      }
      if let preferredMatch = devices.first(where: { $0.id == preferredID }) {
        #expect(picked == preferredMatch)
      } else if let builtIn = devices.first(where: { $0.isBuiltIn }) {
        #expect(picked == builtIn)
      } else {
        #expect(picked == devices[0])
      }
      #expect(picked != nil)
    }
  }
}
