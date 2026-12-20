import Carbon.HIToolbox
import Foundation
import SnapPasteCore

@MainActor
final class GlobalHotKey {
  private static let signature: OSType = 0x534E_5050  // 'SNPP'
  private static let identity = EventHotKeyID(signature: signature, id: 1)

  private let onPressed: @MainActor () -> Void
  private var hotKeyRef: EventHotKeyRef?
  private var handlerRef: EventHandlerRef?

  init(onPressed: @escaping @MainActor () -> Void) {
    self.onPressed = onPressed
    installHandler()
  }

  deinit {
    if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
    if let handlerRef { RemoveEventHandler(handlerRef) }
  }

  @discardableResult
  func register(_ combo: KeyCombo) -> Bool {
    var newRef: EventHotKeyRef?
    let status = RegisterEventHotKey(
      combo.keyCode,
      combo.carbonModifiers,
      Self.identity,
      GetApplicationEventTarget(),
      0,
      &newRef
    )
    guard status == noErr, let newRef else { return false }
    if let hotKeyRef {
      UnregisterEventHotKey(hotKeyRef)
    }
    hotKeyRef = newRef
    return true
  }

  func unregister() {
    if let ref = hotKeyRef {
      UnregisterEventHotKey(ref)
      hotKeyRef = nil
    }
  }

  private func installHandler() {
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard),
      eventKind: UInt32(kEventHotKeyPressed)
    )
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, userData in
        guard let userData else { return noErr }
        MainActor.assumeIsolated {
          let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
          hotKey.onPressed()
        }
        return noErr
      },
      1,
      &spec,
      Unmanaged.passUnretained(self).toOpaque(),
      &handlerRef
    )
  }
}
