import Foundation

public struct KeyCombo: Codable, Equatable, Hashable {
  public var keyCode: UInt32
  public var command: Bool
  public var option: Bool
  public var control: Bool
  public var shift: Bool

  public init(
    keyCode: UInt32,
    command: Bool = false,
    option: Bool = false,
    control: Bool = false,
    shift: Bool = false
  ) {
    self.keyCode = keyCode
    self.command = command
    self.option = option
    self.control = control
    self.shift = shift
  }

  /// Defaults to Option-Command-C: comfortable to press, never types an accent character,
  /// and leaves Handy's Option-Space untouched. Key code 0x08 is kVK_ANSI_C.
  public static let defaultShortcut = KeyCombo(
    keyCode: 0x08, command: true, option: true)

  public var hasModifier: Bool { command || option || control || shift }

  public var isFunctionKey: Bool { Self.functionKeyCodes.contains(keyCode) }

  /// A global shortcut needs a modifier (or a function key) so plain typing still reaches apps.
  public var isValid: Bool { hasModifier || isFunctionKey }

  public var displayString: String {
    var modifiers = ""
    if control { modifiers += "⌃" }
    if option { modifiers += "⌥" }
    if shift { modifiers += "⇧" }
    if command { modifiers += "⌘" }
    return modifiers + keyLabel
  }

  public var carbonModifiers: UInt32 {
    var flags: UInt32 = 0
    if command { flags |= 0x0100 }  // cmdKey
    if shift { flags |= 0x0200 }  // shiftKey
    if option { flags |= 0x0800 }  // optionKey
    if control { flags |= 0x1000 }  // controlKey
    return flags
  }

  public var keyLabel: String { Self.keyLabels[keyCode] ?? "Key \(keyCode)" }

  // Carbon virtual key codes (HIToolbox Events.h) so the core stays Foundation-only.
  private static let functionKeyCodes: Set<UInt32> = [
    0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65, 0x6D,
    0x67, 0x6F, 0x69, 0x6B, 0x71, 0x6A, 0x40, 0x4F, 0x50, 0x5A,
  ]

  private static let keyLabels: [UInt32: String] = makeKeyLabels()

  private static func makeKeyLabels() -> [UInt32: String] {
    var labels: [UInt32: String] = [
      0x00: "A", 0x0B: "B", 0x08: "C", 0x02: "D", 0x0E: "E", 0x03: "F", 0x05: "G",
      0x04: "H", 0x22: "I", 0x26: "J", 0x28: "K", 0x25: "L", 0x2E: "M", 0x2D: "N",
      0x1F: "O", 0x23: "P", 0x0C: "Q", 0x0F: "R", 0x01: "S", 0x11: "T", 0x20: "U",
      0x09: "V", 0x0D: "W", 0x07: "X", 0x10: "Y", 0x06: "Z",
      0x1D: "0", 0x12: "1", 0x13: "2", 0x14: "3", 0x15: "4", 0x17: "5", 0x16: "6",
      0x1A: "7", 0x1C: "8", 0x19: "9",
      0x31: "Space", 0x24: "↩", 0x30: "⇥", 0x33: "⌫", 0x35: "⎋",
      0x7B: "←", 0x7C: "→", 0x7D: "↓", 0x7E: "↑",
      0x18: "=", 0x1B: "-", 0x1E: "]", 0x21: "[", 0x27: "'", 0x29: ";",
      0x2A: "\\", 0x2B: ",", 0x2C: "/", 0x2F: ".", 0x32: "`",
    ]
    let functionKeyCodes: [UInt32] = [
      0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65, 0x6D,
      0x67, 0x6F, 0x69, 0x6B, 0x71, 0x6A, 0x40, 0x4F, 0x50, 0x5A,
    ]
    for (index, code) in functionKeyCodes.enumerated() {
      labels[code] = "F\(index + 1)"
    }
    return labels
  }
}
