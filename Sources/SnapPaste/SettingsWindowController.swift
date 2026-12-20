import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject {
  private weak var controller: CaptureController?
  private var window: NSWindow?

  init(controller: CaptureController) {
    self.controller = controller
    super.init()
  }

  func show() {
    if window == nil {
      buildWindow()
    }
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }

  private func buildWindow() {
    guard let controller else { return }
    let host = NSHostingView(rootView: SettingsView(controller: controller))
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 480, height: 500),
      styleMask: [.titled, .closable, .miniaturizable],
      backing: .buffered,
      defer: false
    )
    window.title = "SnapPaste Settings"
    window.isReleasedWhenClosed = false
    window.contentView = host
    window.center()
    self.window = window
  }
}
