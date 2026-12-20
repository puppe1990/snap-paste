import AppKit
import Carbon.HIToolbox
import SnapPasteCore
import SwiftUI

private final class ShortcutRecorderModel: ObservableObject {
  @Published private(set) var isRecording = false
  @Published private(set) var hint: String?
  private var monitor: Any?

  func start(onRecord: @escaping (KeyCombo) -> Void) {
    stop()
    isRecording = true
    hint = nil
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self else { return event }
      return self.handle(event: event, onRecord: onRecord)
    }
  }

  func stop() {
    if let monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
    isRecording = false
  }

  private func handle(event: NSEvent, onRecord: (KeyCombo) -> Void) -> NSEvent? {
    guard event.keyCode != UInt16(kVK_Escape) else {
      stop()
      return nil
    }
    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
    let candidate = KeyCombo(
      keyCode: UInt32(event.keyCode),
      command: flags.contains(.command),
      option: flags.contains(.option),
      control: flags.contains(.control),
      shift: flags.contains(.shift)
    )
    guard candidate.isValid else {
      hint = "Add ⌘, ⌥, ⌃, or ⇧ (or pick a function key like F6)."
      return nil
    }
    onRecord(candidate)
    stop()
    return nil
  }
}

struct ShortcutRecorderView: View {
  let combo: KeyCombo
  let onRecord: (KeyCombo) -> Void
  let onRecordingChanged: (Bool) -> Void
  @StateObject private var model = ShortcutRecorderModel()

  var body: some View {
    HStack(spacing: 8) {
      Button(model.isRecording ? "Press keys…" : combo.displayString) {
        if model.isRecording {
          model.stop()
        } else {
          model.start(onRecord: onRecord)
        }
      }
      .frame(minWidth: 96)
      if model.isRecording {
        Button("Cancel") {
          model.stop()
        }
        Text(model.hint ?? "Press a shortcut with ⌘, ⌥, ⌃, or ⇧. Esc cancels.")
          .font(.caption)
          .foregroundStyle(model.hint == nil ? Color.secondary : Color.red)
      }
    }
    .onChange(of: model.isRecording) { _, recording in
      onRecordingChanged(recording)
    }
    .onDisappear {
      model.stop()
      onRecordingChanged(false)
    }
  }
}
