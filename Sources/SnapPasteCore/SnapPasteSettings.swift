import Foundation

public struct SnapPasteSettings: Codable, Equatable {
  public static let countdownRange: ClosedRange<TimeInterval> = 0...5

  public var shortcut: KeyCombo
  public var cameraID: String?
  public var countdown: TimeInterval
  public var mirrorPhoto: Bool
  public var captureAction: CaptureAction

  public static let standard = SnapPasteSettings(
    shortcut: .defaultShortcut,
    cameraID: nil,
    countdown: 1.0,
    mirrorPhoto: true,
    captureAction: .saveToDownloadsAndCopyPath
  )

  public init(
    shortcut: KeyCombo,
    cameraID: String?,
    countdown: TimeInterval,
    mirrorPhoto: Bool,
    captureAction: CaptureAction
  ) {
    self.shortcut = shortcut
    self.cameraID = cameraID
    self.countdown = countdown
    self.mirrorPhoto = mirrorPhoto
    self.captureAction = captureAction
  }

  private enum CodingKeys: String, CodingKey {
    case shortcut
    case cameraID
    case countdown
    case mirrorPhoto
    case captureAction
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let fallback = SnapPasteSettings.standard
    self.shortcut = try container.decode(KeyCombo.self, forKey: .shortcut)
    self.cameraID = try container.decodeIfPresent(String.self, forKey: .cameraID)
    self.countdown = try container.decode(TimeInterval.self, forKey: .countdown)
    self.mirrorPhoto = try container.decode(Bool.self, forKey: .mirrorPhoto)
    self.captureAction =
      (try? container.decodeIfPresent(CaptureAction.self, forKey: .captureAction))
      ?? fallback.captureAction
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
