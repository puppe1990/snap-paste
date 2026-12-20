import AVFoundation
import SwiftUI

struct CameraPreviewView: NSViewRepresentable {
  let session: AVCaptureSession

  func makeNSView(context: Context) -> CameraPreviewNSView {
    let view = CameraPreviewNSView()
    view.attach(session: session)
    return view
  }

  func updateNSView(_ nsView: CameraPreviewNSView, context: Context) {
    nsView.attach(session: session)
  }
}

final class CameraPreviewNSView: NSView {
  private let previewLayer = AVCaptureVideoPreviewLayer()

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    wantsLayer = true
    layer = previewLayer
    previewLayer.videoGravity = .resizeAspectFill
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is not supported")
  }

  func attach(session: AVCaptureSession) {
    if previewLayer.session !== session {
      previewLayer.session = session
    }
    mirrorIfSupported()
  }

  override func layout() {
    super.layout()
    previewLayer.frame = bounds
    mirrorIfSupported()
  }

  private func mirrorIfSupported() {
    guard let connection = previewLayer.connection, connection.isVideoMirroringSupported else {
      return
    }
    connection.automaticallyAdjustsVideoMirroring = false
    connection.isVideoMirrored = true
  }
}
