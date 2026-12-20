import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public protocol ImagePreparing {
  func clipboardPNG(from image: CGImage, mirrorHorizontally: Bool) throws -> Data
}

public enum ImagePipelineError: Error, Equatable, LocalizedError {
  case mirroringFailed(width: Int, height: Int)
  case pngEncodingFailed(width: Int, height: Int)

  public var errorDescription: String? {
    switch self {
    case .mirroringFailed(let width, let height):
      return "Couldn't mirror the \(width)x\(height) camera image."
    case .pngEncodingFailed(let width, let height):
      return "Couldn't encode a \(width)x\(height) PNG of the camera image."
    }
  }
}

public struct ImagePipeline: ImagePreparing {
  public init() {}

  public func clipboardPNG(from image: CGImage, mirrorHorizontally: Bool) throws -> Data {
    let output = mirrorHorizontally ? try mirrored(image) : image
    return try encodePNG(output)
  }

  private func mirrored(_ image: CGImage) throws -> CGImage {
    let width = image.width
    let height = image.height
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
    guard
      let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: bitmapInfo.rawValue
      )
    else {
      throw ImagePipelineError.mirroringFailed(width: width, height: height)
    }
    context.translateBy(x: CGFloat(width), y: 0)
    context.scaleBy(x: -1, y: 1)
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let reflected = context.makeImage() else {
      throw ImagePipelineError.mirroringFailed(width: width, height: height)
    }
    return reflected
  }

  private func encodePNG(_ image: CGImage) throws -> Data {
    guard
      let buffer = CFDataCreateMutable(kCFAllocatorDefault, 0),
      let destination = CGImageDestinationCreateWithData(
        buffer, UTType.png.identifier as CFString, 1, nil)
    else {
      throw ImagePipelineError.pngEncodingFailed(width: image.width, height: image.height)
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
      throw ImagePipelineError.pngEncodingFailed(width: image.width, height: image.height)
    }
    return buffer as Data
  }
}
