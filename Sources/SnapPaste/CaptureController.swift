import AVFoundation
import AppKit
import Combine
import SnapPasteCore
import SwiftUI

enum CapturePhase: Equatable {
  case idle
  case warming
  case countdown(remaining: TimeInterval)
  case capturing
}

enum CaptureControllerError: Error, LocalizedError, Equatable {
  case cameraPermissionDenied

  var errorDescription: String? {
    switch self {
    case .cameraPermissionDenied:
      return
        "Camera access is off. Enable SnapPaste in System Settings → Privacy & Security → Camera."
    }
  }
}

struct AlertContent: Equatable {
  let title: String
  let message: String
  let settingsURL: URL?

  init(error: Error) {
    if error as? CaptureControllerError == .cameraPermissionDenied {
      title = "Camera access is off"
      message = "Enable SnapPaste in System Settings → Privacy & Security → Camera, then try again."
      settingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")
      return
    }
    if let failure = error as? PhotoSaveFailure {
      switch failure {
      case .imagePreparationFailed(let reason):
        title = "Couldn't prepare the photo"
        message = reason
      case .fileWriteFailed(let reason):
        title = "Couldn't save the photo"
        message = reason
      case .pathCopyFailed(let path):
        title = "Photo saved, but the path wasn't copied"
        message =
          "The photo was saved to \(path), but the clipboard rejected its path. Copy it manually."
      }
      settingsURL = nil
      return
    }
    if let failure = error as? PhotoPasteFailure {
      switch failure {
      case .pasteNotPermitted:
        title = "Accessibility access is needed"
        message =
          "The photo is already on your clipboard. Allow SnapPaste under System Settings → Privacy & Security → Accessibility to paste automatically."
        settingsURL = URL(
          string:
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
      case .clipboardRejected(let bytes):
        title = "Couldn't copy the photo"
        message = "The clipboard rejected the \(bytes)-byte PNG. Try taking the photo again."
        settingsURL = nil
      case .imagePreparationFailed(let reason):
        title = "Couldn't prepare the photo"
        message = reason
        settingsURL = nil
      }
      return
    }
    title = "Couldn't take the photo"
    message = error.localizedDescription
    settingsURL = nil
  }
}

@MainActor
final class CaptureController: ObservableObject {
  @Published private(set) var settings: SnapPasteSettings
  @Published private(set) var phase: CapturePhase = .idle
  @Published private(set) var shortcutIssue: String?

  let camera: CameraService
  var previewSession: AVCaptureSession { camera.session }
  var isBusy: Bool { phase != .idle }

  private let store: SettingsStore
  private let clipboard: PasteboardImageWriter
  private let textClipboard: PasteboardTextWriter
  private let photoWriter: DownloadsPhotoWriter
  private let pasteDispatcher: PasteEventDispatcher
  private lazy var previewPanel = PreviewPanelController(controller: self)
  private lazy var settingsWindow = SettingsWindowController(controller: self)
  private var hotKey: GlobalHotKey?
  private var captureTask: Task<Void, Never>?
  private var snapRequested = false
  private var targetApplication: NSRunningApplication?
  private var isRecordingShortcut = false

  init(store: SettingsStore = SettingsStore()) {
    self.store = store
    self.settings = store.load()
    self.camera = CameraService()
    self.clipboard = PasteboardImageWriter()
    self.textClipboard = PasteboardTextWriter()
    self.photoWriter = DownloadsPhotoWriter()
    self.pasteDispatcher = PasteEventDispatcher()
  }

  func start() {
    SystemPermissions.promptForAccessibilityIfNeeded()
    let hotKey = GlobalHotKey { [weak self] in
      self?.trigger()
    }
    self.hotKey = hotKey
    registerHotKey(settings.shortcut)
  }

  func shutdown() {
    captureTask?.cancel()
    hotKey?.unregister()
  }

  func trigger() {
    switch phase {
    case .idle:
      startCapture()
    case .warming, .countdown:
      snapRequested = true
    case .capturing:
      break
    }
  }

  func cancel() {
    captureTask?.cancel()
  }

  func openSettings() {
    settingsWindow.show()
  }

  func binding<Value>(_ keyPath: WritableKeyPath<SnapPasteSettings, Value>) -> Binding<Value> {
    Binding(
      get: { self.settings[keyPath: keyPath] },
      set: { value in self.update { $0[keyPath: keyPath] = value } }
    )
  }

  func setShortcut(_ combo: KeyCombo) {
    guard combo.isValid else { return }
    update { $0.shortcut = combo }
  }

  func setShortcutRecording(_ recording: Bool) {
    guard recording != isRecordingShortcut else { return }
    isRecordingShortcut = recording
    if recording {
      hotKey?.unregister()
    } else {
      registerHotKey(settings.shortcut)
    }
  }

  private func update(_ change: (inout SnapPasteSettings) -> Void) {
    var next = settings
    change(&next)
    next = next.sanitized()
    guard next != settings else { return }
    let shortcutChanged = next.shortcut != settings.shortcut
    settings = next
    store.save(next)
    if shortcutChanged && !isRecordingShortcut {
      registerHotKey(next.shortcut)
    }
  }

  private func registerHotKey(_ combo: KeyCombo) {
    guard let hotKey else { return }
    if hotKey.register(combo) {
      shortcutIssue = nil
    } else {
      shortcutIssue =
        "\(combo.displayString) is unavailable — it may be used by another app. Pick another shortcut in Settings."
    }
  }

  private func startCapture() {
    targetApplication = NSWorkspace.shared.frontmostApplication
    snapRequested = false
    phase = .warming
    previewPanel.show()
    captureTask = Task { [weak self] in
      await self?.runCapture()
    }
  }

  private func runCapture() async {
    do {
      try await performCapture()
    } catch is CancellationError {
      // Cancelled from the menu bar; nothing to paste.
    } catch {
      await presentFailure(error)
    }
    previewPanel.hide()
    await camera.stop()
    phase = .idle
    captureTask = nil
  }

  private func performCapture() async throws {
    guard await CameraService.requestAccessIfNeeded() else {
      throw CaptureControllerError.cameraPermissionDenied
    }
    _ = try await camera.start(preferredCameraID: settings.cameraID)
    try Task.checkCancellation()
    try await waitForCountdown()
    try Task.checkCancellation()
    phase = .capturing
    previewPanel.hide()
    switch settings.captureAction {
    case .saveToDownloadsAndCopyPath:
      let flow = PhotoSaveFlow(
        camera: camera, fileWriter: photoWriter, clipboard: textClipboard)
      try await flow.captureAndSave(mirrorHorizontally: settings.mirrorPhoto)
    case .copyImageAndPaste:
      let flow = PhotoPasteFlow(camera: camera, clipboard: clipboard, paste: pasteDispatcher)
      try await flow.captureAndPaste(mirrorHorizontally: settings.mirrorPhoto)
    }
  }

  private func waitForCountdown() async throws {
    let duration = settings.countdown
    guard duration > 0, !snapRequested else { return }
    let startedAt = Date()
    while true {
      try Task.checkCancellation()
      let remaining = max(0, duration - Date().timeIntervalSince(startedAt))
      phase = .countdown(remaining: remaining)
      if remaining <= 0 || snapRequested {
        return
      }
      try await Task.sleep(nanoseconds: 40_000_000)
    }
  }

  private func presentFailure(_ error: Error) async {
    previewPanel.hide()
    let content = AlertContent(error: error)
    let alert = NSAlert()
    alert.messageText = content.title
    alert.informativeText = content.message
    alert.alertStyle = .warning
    if content.settingsURL != nil {
      alert.addButton(withTitle: "Open System Settings")
      alert.addButton(withTitle: "Close")
    } else {
      alert.addButton(withTitle: "OK")
    }
    NSApp.activate(ignoringOtherApps: true)
    let response = alert.runModal()
    if let url = content.settingsURL, response == .alertFirstButtonReturn {
      NSWorkspace.shared.open(url)
    }
    if let targetApplication,
      targetApplication.processIdentifier != ProcessInfo.processInfo.processIdentifier
    {
      targetApplication.activate(options: [])
    }
  }
}
