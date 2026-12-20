import Foundation

public struct SnapPasteSettings: Codable, Equatable {
  public static let countdownRange: ClosedRange<TimeInterval> = 0...5

  public var shortcut: KeyCombo
  public var cameraID: String?
  public var countdown: TimeInterval
  public var mirrorPhoto: Bool

  public static let standard = SnapPasteSettings(
    shortcut: .defaultShortcut,
    cameraID: nil,
    countdown: 1.0,
    mirrorPhoto: true
  )

  public init(
    shortcut: KeyCombo,
    cameraID: String?,
    countdown: TimeInterval,
    mirrorPhoto: Bool
  ) {
    self.shortcut = shortcut
    self.cameraID = cameraID
    self.countdown = countdown
    self.mirrorPhoto = mirrorPhoto
  }

  public func sanitized() -> SnapPasteSettings {
    var result = self
    if !result.shortcut.isValid {
      result.shortcut = .defaultShortcut
    }
    if !result.countdown.isFinite {
      result.countdown = Self.standard.countdown
    }
    result.countdown = min(
      max(result.countdown, Self.countdownRange.lowerBound),
      Self.countdownRange.upperBound
    )
    if let cameraID = result.cameraID,
      cameraID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    {
      result.cameraID = nil
    }
    return result
  }
}
