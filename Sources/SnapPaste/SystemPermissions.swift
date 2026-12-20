import ApplicationServices

enum SystemPermissions {
  static func isAccessibilityTrusted() -> Bool {
    AXIsProcessTrusted()
  }

  /// Registers SnapPaste in the Accessibility list and shows the system prompt when not trusted.
  @discardableResult
  static func promptForAccessibilityIfNeeded() -> Bool {
    if ProcessInfo.processInfo.environment["SNAPPASTE_SKIP_ACCESSIBILITY_PROMPT"] == "1" {
      return false
    }
    let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    let options = [key: true] as CFDictionary
    return AXIsProcessTrustedWithOptions(options)
  }
}
