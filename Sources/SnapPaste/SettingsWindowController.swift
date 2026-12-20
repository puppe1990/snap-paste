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
    let size = NSSize(width: 480, height: 560)
    let host = NSHostingView(rootView: SettingsView(controller: controller))
    host.frame = NSRect(origin: .zero, size: size)
    let window = NSWindow(
      contentRect: NSRect(origin: .zero, size: size),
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
