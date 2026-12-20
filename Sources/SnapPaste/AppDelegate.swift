import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  let controller = CaptureController()

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.setActivationPolicy(.accessory)
    controller.start()
  }

  func applicationWillTerminate(_ notification: Notification) {
    controller.shutdown()
  }
}
