import Carbon.HIToolbox
import Foundation
import SnapPasteCore
import Testing

@Suite("KeyCombo")
struct KeyComboTests {
  @Test("default shortcut is option-command-C and valid")
  func defaultShortcut() {
    let combo = KeyCombo.defaultShortcut
    #expect(combo.keyCode == UInt32(kVK_ANSI_C))
    #expect(combo.command && combo.option)
    #expect(!combo.shift && !combo.control)
    #expect(combo.isValid)
    #expect(combo.displayString == "⌥⌘C")
  }

  @Test("display string follows control-option-shift-command order")
  func displayOrder() {
    let all = KeyCombo(
      keyCode: UInt32(kVK_ANSI_A), command: true, option: true, control: true, shift: true)
    #expect(all.displayString == "⌃⌥⇧⌘A")
    let controlOnly = KeyCombo(keyCode: UInt32(kVK_ANSI_S), control: true)
    #expect(controlOnly.displayString == "⌃S")
  }

  @Test("letters, digits and special keys have labels")
  func keyLabels() {
    let letters: [(Int, String)] = [
      (kVK_ANSI_A, "A"), (kVK_ANSI_B, "B"), (kVK_ANSI_C, "C"), (kVK_ANSI_D, "D"),
      (kVK_ANSI_E, "E"), (kVK_ANSI_F, "F"), (kVK_ANSI_G, "G"), (kVK_ANSI_H, "H"),
      (kVK_ANSI_I, "I"), (kVK_ANSI_J, "J"), (kVK_ANSI_K, "K"), (kVK_ANSI_L, "L"),
      (kVK_ANSI_M, "M"), (kVK_ANSI_N, "N"), (kVK_ANSI_O, "O"), (kVK_ANSI_P, "P"),
      (kVK_ANSI_Q, "Q"), (kVK_ANSI_R, "R"), (kVK_ANSI_S, "S"), (kVK_ANSI_T, "T"),
      (kVK_ANSI_U, "U"), (kVK_ANSI_V, "V"), (kVK_ANSI_W, "W"), (kVK_ANSI_X, "X"),
      (kVK_ANSI_Y, "Y"), (kVK_ANSI_Z, "Z"),
    ]
    for (code, label) in letters {
      #expect(KeyCombo(keyCode: UInt32(code), command: true).keyLabel == label)
    }
    let digits: [(Int, String)] = [
      (kVK_ANSI_0, "0"), (kVK_ANSI_1, "1"), (kVK_ANSI_2, "2"), (kVK_ANSI_3, "3"),
      (kVK_ANSI_4, "4"), (kVK_ANSI_5, "5"), (kVK_ANSI_6, "6"), (kVK_ANSI_7, "7"),
      (kVK_ANSI_8, "8"), (kVK_ANSI_9, "9"),
    ]
    for (code, label) in digits {
      #expect(KeyCombo(keyCode: UInt32(code), command: true).keyLabel == label)
    }
    #expect(KeyCombo(keyCode: UInt32(kVK_Space)).keyLabel == "Space")
    #expect(KeyCombo(keyCode: UInt32(kVK_Return)).keyLabel == "↩")
    #expect(KeyCombo(keyCode: UInt32(kVK_LeftArrow)).keyLabel == "←")
    #expect(KeyCombo(keyCode: 999).keyLabel == "Key 999")
  }

  @Test("function keys are valid without modifiers; plain keys are not")
  func validity() {
    #expect(KeyCombo(keyCode: UInt32(kVK_F1)).isValid)
    #expect(KeyCombo(keyCode: UInt32(kVK_F20)).isValid)
    #expect(KeyCombo(keyCode: UInt32(kVK_F1)).isFunctionKey)
    #expect(!KeyCombo(keyCode: UInt32(kVK_ANSI_A)).isValid)
    #expect(KeyCombo(keyCode: UInt32(kVK_ANSI_A), command: true).isValid)
    #expect(KeyCombo(keyCode: UInt32(kVK_ANSI_6), shift: true).isValid)
  }

  @Test("carbon modifiers mirror Carbon flag constants")
  func carbonModifiers() {
    let all = KeyCombo(keyCode: 0, command: true, option: true, control: true, shift: true)
    #expect(all.carbonModifiers == UInt32(cmdKey | shiftKey | optionKey | controlKey))
    #expect(KeyCombo(keyCode: 0).carbonModifiers == 0)
    #expect(KeyCombo(keyCode: 0, command: true).carbonModifiers == UInt32(cmdKey))
    #expect(KeyCombo(keyCode: 0, shift: true).carbonModifiers == UInt32(shiftKey))
    #expect(KeyCombo(keyCode: 0, option: true).carbonModifiers == UInt32(optionKey))
    #expect(KeyCombo(keyCode: 0, control: true).carbonModifiers == UInt32(controlKey))
  }

  @Test("codable round-trip preserves every field")
  func codableRoundTrip() throws {
    var rng = SeededRNG(seed: 0xC0FFEE)
    for _ in 0..<64 {
      let combo = KeyCombo(
        keyCode: UInt32.random(in: 0..<128, using: &rng),
        command: Bool.random(using: &rng),
        option: Bool.random(using: &rng),
        control: Bool.random(using: &rng),
        shift: Bool.random(using: &rng)
      )
      let data = try JSONEncoder().encode(combo)
      let decoded = try JSONDecoder().decode(KeyCombo.self, from: data)
      #expect(decoded == combo)
    }
  }

  @Test("seeded property: validity and display invariants hold across 200 random combos")
  func seededProperty() {
    var rng = SeededRNG(seed: 42)
    for _ in 0..<200 {
      let combo = KeyCombo(
        keyCode: UInt32.random(in: 0..<128, using: &rng),
        command: Bool.random(using: &rng),
        option: Bool.random(using: &rng),
        control: Bool.random(using: &rng),
        shift: Bool.random(using: &rng)
      )
      #expect(combo.isValid == (combo.hasModifier || combo.isFunctionKey))
      #expect(combo.displayString.hasSuffix(combo.keyLabel))
      let modifierCount = [combo.control, combo.option, combo.shift, combo.command]
        .filter { $0 }.count
      #expect(combo.displayString.count == combo.keyLabel.count + modifierCount)
      #expect(combo.carbonModifiers & ~UInt32(cmdKey | shiftKey | optionKey | controlKey) == 0)
      #expect(combo.displayString == combo.displayString)
    }
  }
}
