@preconcurrency import AVFoundation
import CoreGraphics
import ImageIO
import SnapPasteCore

enum CameraServiceError: Error, LocalizedError {
  case noCamera
  case inputFailed(cameraName: String, reason: String)
  case inputRejected(cameraName: String)
  case outputRejected
  case captureFailed(reason: String)

  var errorDescription: String? {
    switch self {
    case .noCamera:
      return "No camera is available on this Mac."
    case .inputFailed(let cameraName, let reason):
      return "Couldn't open camera “\(cameraName)”: \(reason)"
    case .inputRejected(let cameraName):
      return "macOS rejected the camera input “\(cameraName)”."
    case .outputRejected:
      return "macOS rejected the photo output on this camera."
    case .captureFailed(let reason):
      return "The camera couldn't take the photo: \(reason)"
    }
  }
}

final class CameraService: PhotoCapturing, @unchecked Sendable {
  // Session mutation is serialized on `sessionQueue`; `session` itself is read by the preview layer on main.
  let session = AVCaptureSession()
  private let photoOutput = AVCapturePhotoOutput()
  private let sessionQueue = DispatchQueue(label: "com.gestaobem.snap-paste.camera-session")
  private var activeInput: AVCaptureDeviceInput?
  private var photoDelegate: PhotoCaptureDelegate?

  static func availableCameras() -> [CameraDeviceInfo] {
    discovery().devices.map(info)
  }

  static func authorizationStatus() -> AVAuthorizationStatus {
    AVCaptureDevice.authorizationStatus(for: .video)
  }

  static func requestAccessIfNeeded() async -> Bool {
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      return true
    case .notDetermined:
      return await AVCaptureDevice.requestAccess(for: .video)
    default:
      return false
    }
  }

  private static func discovery() -> AVCaptureDevice.DiscoverySession {
    AVCaptureDevice.DiscoverySession(
      deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
      mediaType: .video,
      position: .unspecified
    )
  }

  private static func info(for device: AVCaptureDevice) -> CameraDeviceInfo {
    CameraDeviceInfo(
      id: device.uniqueID,
      name: device.localizedName,
      isBuiltIn: device.deviceType == .builtInWideAngleCamera
    )
  }

  func start(preferredCameraID: String?) async throws -> CameraDeviceInfo {
    let devices = Self.discovery().devices
    let infos = devices.map(Self.info)
    guard
      let picked = CameraSelection.pick(from: infos, preferredID: preferredCameraID),
      let index = infos.firstIndex(of: picked)
    else {
      throw CameraServiceError.noCamera
    }
    let device = devices[index]
    try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<Void, Error>) in
      sessionQueue.async {
        do {
          try self.configure(with: device)
          if !self.session.isRunning {
            self.session.startRunning()
          }
          continuation.resume()
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
    return picked
  }

  func stop() async {
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      sessionQueue.async {
        if self.session.isRunning {
          self.session.stopRunning()
        }
        continuation.resume()
      }
    }
  }

  func capturePhoto() async throws -> CGImage {
    try await withCheckedThrowingContinuation {
      (continuation: CheckedContinuation<CGImage, Error>) in
      let delegate = PhotoCaptureDelegate { result in
        continuation.resume(with: result)
      }
      photoDelegate = delegate
      let settings: AVCapturePhotoSettings
      if photoOutput.availablePhotoCodecTypes.contains(.jpeg) {
        settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
      } else {
        settings = AVCapturePhotoSettings()
      }
      photoOutput.capturePhoto(with: settings, delegate: delegate)
    }
  }

  private func configure(with device: AVCaptureDevice) throws {
    session.beginConfiguration()
    defer { session.commitConfiguration() }
    if session.canSetSessionPreset(.photo) {
      session.sessionPreset = .photo
    } else if session.canSetSessionPreset(.high) {
      session.sessionPreset = .high
    }
    if let activeInput {
      session.removeInput(activeInput)
      self.activeInput = nil
    }
    let input: AVCaptureDeviceInput
    do {
      input = try AVCaptureDeviceInput(device: device)
    } catch {
      throw CameraServiceError.inputFailed(
        cameraName: device.localizedName,
        reason: error.localizedDescription
      )
    }
    guard session.canAddInput(input) else {
      throw CameraServiceError.inputRejected(cameraName: device.localizedName)
    }
    session.addInput(input)
    activeInput = input
    if !session.outputs.contains(photoOutput) {
      guard session.canAddOutput(photoOutput) else {
        throw CameraServiceError.outputRejected
      }
      session.addOutput(photoOutput)
    }
  }
}

private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
  private let completion: (Result<CGImage, Error>) -> Void
  private var finished = false

  init(completion: @escaping (Result<CGImage, Error>) -> Void) {
    self.completion = completion
    super.init()
  }

  func photoOutput(
    _ output: AVCapturePhotoOutput,
    didFinishProcessingPhoto photo: AVCapturePhoto,
    error: Error?
  ) {
    guard !finished else { return }
    finished = true
    if let error {
      completion(.failure(CameraServiceError.captureFailed(reason: error.localizedDescription)))
      return
    }
    if let image = photo.cgImageRepresentation() {
      completion(.success(image))
      return
    }
    if let data = photo.fileDataRepresentation(),
      let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    {
      completion(.success(image))
      return
    }
    completion(
      .failure(CameraServiceError.captureFailed(reason: "The camera returned an empty photo.")))
  }

  func photoOutput(
    _ output: AVCapturePhotoOutput,
    didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
    error: Error?
  ) {
    guard let error, !finished else { return }
    finished = true
    completion(.failure(CameraServiceError.captureFailed(reason: error.localizedDescription)))
  }
}
