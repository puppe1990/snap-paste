import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics
import SnapPasteCore

struct PasteEventDispatcher: PasteDispatching {
  func dispatchPaste() -> Bool {
    guard AXIsProcessTrusted() else { return false }
    guard let source = CGEventSource(stateID: .hidSystemState) else { return false }
    let keyCode = CGKeyCode(kVK_ANSI_V)
    guard
      let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
      let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
    else {
      return false
    }
    keyDown.flags = .maskCommand
    keyUp.flags = .maskCommand
    // Give the target app a beat to regain focus after the preview panel closes.
    usleep(25_000)
    keyDown.post(tap: .cghidEventTap)
    usleep(12_000)
    keyUp.post(tap: .cghidEventTap)
    return true
  }
}
