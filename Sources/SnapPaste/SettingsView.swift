import AVFoundation
import ApplicationServices
import SnapPasteCore
import SwiftUI

struct SettingsView: View {
  @ObservedObject var controller: CaptureController
  @State private var cameras: [CameraDeviceInfo] = []
  @State private var cameraGranted = false
  @State private var accessibilityGranted = false

  private static let countdownChoices: [TimeInterval] = [0, 0.5, 1, 1.5, 2, 3, 5]

  var body: some View {
    Form {
      Section("After capture") {
        Picker("Action", selection: controller.binding(\.captureAction)) {
          Text("Save to ~/Downloads/\(DownloadsPhotoWriter.folderName) and copy path")
            .tag(CaptureAction.saveToDownloadsAndCopyPath)
          Text("Copy image and paste (⌘V)")
            .tag(CaptureAction.copyImageAndPaste)
        }
        Text(actionHint)
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      Section("Shortcut") {
        LabeledContent("Take photo") {
          ShortcutRecorderView(
            combo: controller.settings.shortcut,
            onRecord: { combo in
              controller.setShortcut(combo)
            },
            onRecordingChanged: { recording in
              controller.setShortcutRecording(recording)
            }
          )
        }
        if let issue = controller.shortcutIssue {
          Text(issue)
            .font(.caption)
            .foregroundStyle(.red)
        }
      }

      Section("Camera") {
        Picker("Camera", selection: controller.binding(\.cameraID)) {
          Text("Default (built-in first)").tag(String?.none)
          if let selectedID = controller.settings.cameraID,
            !cameras.contains(where: { $0.id == selectedID })
          {
            Text("Unavailable camera").tag(Optional(selectedID))
          }
          ForEach(cameras, id: \.id) { camera in
            Text(camera.name).tag(Optional(camera.id))
          }
        }
        Button("Refresh camera list") {
          cameras = CameraService.availableCameras()
        }
        Toggle("Mirror photo horizontally", isOn: controller.binding(\.mirrorPhoto))
        Picker("Countdown", selection: controller.binding(\.countdown)) {
          ForEach(Self.countdownChoices, id: \.self) { choice in
            Text(Self.countdownLabel(for: choice)).tag(choice)
          }
        }
      }

      Section("Permissions") {
        LabeledContent("Camera") {
          permissionBadge(granted: cameraGranted)
        }
        LabeledContent("Accessibility (to paste)") {
          permissionBadge(granted: accessibilityGranted)
        }
        HStack(spacing: 8) {
          Button("Open Camera Settings") {
            openSettingsPane(
              "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")
          }
          Button("Open Accessibility Settings") {
            openSettingsPane(
              "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
          }
        }
        Text(
          "Accessibility is only needed for the copy-and-paste option: it lets SnapPaste press ⌘V in the app you were using."
        )
        .font(.caption)
        .foregroundStyle(.secondary)
      }

      HStack {
        Spacer()
        Button("Refresh status") {
          refresh()
        }
      }
    }
    .formStyle(.grouped)
    .frame(width: 480, height: 560)
    .onAppear { refresh() }
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      refresh()
    }
  }

  private var actionHint: String {
    switch controller.settings.captureAction {
    case .saveToDownloadsAndCopyPath:
      return
        "Each photo is saved as a PNG in ~/Downloads/\(DownloadsPhotoWriter.folderName) and its file path is copied to the clipboard."
    case .copyImageAndPaste:
      return
        "The photo is copied to the clipboard and pasted into the app you were using."
    }
  }

  private func permissionBadge(granted: Bool) -> some View {
    Label(
      granted ? "Granted" : "Not granted",
      systemImage: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
    )
    .foregroundStyle(granted ? Color.green : Color.orange)
  }

  private static func countdownLabel(for value: TimeInterval) -> String {
    value == 0 ? "Off (snap as soon as the camera is ready)" : String(format: "%.1f s", value)
  }

  private func refresh() {
    cameras = CameraService.availableCameras()
    cameraGranted = CameraService.authorizationStatus() == .authorized
    accessibilityGranted = SystemPermissions.isAccessibilityTrusted()
  }

  private func openSettingsPane(_ string: String) {
    guard let url = URL(string: string) else { return }
    NSWorkspace.shared.open(url)
  }
}
