import Foundation

public struct CameraDeviceInfo: Equatable, Hashable, Sendable {
  public let id: String
  public let name: String
  public let isBuiltIn: Bool

  public init(id: String, name: String, isBuiltIn: Bool) {
    self.id = id
    self.name = name
    self.isBuiltIn = isBuiltIn
  }
}

public enum CameraSelection {
  /// Preferred device if still connected, else the built-in camera, else the first device.
  public static func pick(
    from devices: [CameraDeviceInfo],
    preferredID: String?
  ) -> CameraDeviceInfo? {
    if let preferredID, let match = devices.first(where: { $0.id == preferredID }) {
      return match
    }
    return devices.first(where: \.isBuiltIn) ?? devices.first
  }
}
