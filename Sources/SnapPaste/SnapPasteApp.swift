import AppKit
import SwiftUI

@main
struct SnapPasteApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

  var body: some Scene {
    MenuBarExtra {
      MenuBarMenu(controller: appDelegate.controller)
    } label: {
      Image(systemName: "camera.viewfinder")
    }
    .menuBarExtraStyle(.menu)
  }
}

struct MenuBarMenu: View {
  @ObservedObject var controller: CaptureController

  var body: some View {
    Button("Take Photo  \(controller.settings.shortcut.displayString)") {
      controller.trigger()
    }
    if controller.isBusy {
      Button("Cancel Capture") {
        controller.cancel()
      }
    }
    if let issue = controller.shortcutIssue {
      Divider()
      Text(issue)
    }
    Divider()
    Button("Settings…") {
      controller.openSettings()
    }
    Divider()
    Button("Quit SnapPaste") {
      NSApp.terminate(nil)
    }
  }
}
