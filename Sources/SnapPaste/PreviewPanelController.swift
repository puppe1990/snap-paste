import AppKit
import SwiftUI

@MainActor
final class PreviewPanelController {
  private let panel: NSPanel

  init(controller: CaptureController) {
    let size = NSSize(width: 400, height: 280)
    let panel = NSPanel(
      contentRect: NSRect(origin: .zero, size: size),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.becomesKeyOnlyIfNeeded = true
    let host = NSHostingView(rootView: CapturePreviewView(controller: controller))
    host.frame = NSRect(origin: .zero, size: size)
    panel.contentView = host
    self.panel = panel
  }

  func show() {
    positionOnCurrentScreen()
    panel.orderFrontRegardless()
  }

  func hide() {
    panel.orderOut(nil)
  }

  private func positionOnCurrentScreen() {
    let mouse = NSEvent.mouseLocation
    let screen =
      NSScreen.screens.first(where: { $0.frame.contains(mouse) })
      ?? NSScreen.main
      ?? NSScreen.screens.first
    guard let frame = screen?.frame else { return }
    let size = panel.frame.size
    panel.setFrameOrigin(
      NSPoint(
        x: frame.midX - size.width / 2,
        y: frame.midY - size.height / 2 + 40
      )
    )
  }
}
