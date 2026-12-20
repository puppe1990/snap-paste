import Foundation

public struct CountdownTimeline: Equatable {
  public let duration: TimeInterval

  public init(duration: TimeInterval) {
    self.duration = max(0, duration)
  }

  public func progress(remaining: TimeInterval) -> Double {
    guard duration > 0 else { return 1 }
    let clamped = min(max(remaining, 0), duration)
    return 1 - clamped / duration
  }

  public func label(remaining: TimeInterval) -> String {
    let clamped = min(max(remaining, 0), duration)
    return String(format: "%.1fs", locale: Locale(identifier: "en_US_POSIX"), clamped)
  }
}
