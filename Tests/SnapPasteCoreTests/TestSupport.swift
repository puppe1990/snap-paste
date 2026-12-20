import CoreGraphics
import Foundation
import ImageIO

struct SeededRNG: RandomNumberGenerator {
  private var state: UInt64

  init(seed: UInt64) {
    state = seed
  }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

struct TestFailure: LocalizedError {
  let message: String

  var errorDescription: String? { message }
}

func randomBytes(count: Int, using rng: inout SeededRNG) -> Data {
  var bytes = [UInt8](repeating: 0, count: count)
  for index in bytes.indices {
    bytes[index] = UInt8.random(in: 0...255, using: &rng)
  }
  return Data(bytes)
}

func makeCGImage(width: Int, height: Int, rgbaBytes: [UInt8]) -> CGImage {
  precondition(rgbaBytes.count == width * height * 4)
  let data = Data(rgbaBytes)
  guard
    let provider = CGDataProvider(data: data as CFData),
    let image = CGImage(
      width: width,
      height: height,
      bitsPerComponent: 8,
      bitsPerPixel: 32,
      bytesPerRow: width * 4,
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
      provider: provider,
      decode: nil,
      shouldInterpolate: false,
      intent: .defaultIntent
    )
  else {
    fatalError("Could not create a \(width)x\(height) test CGImage from \(rgbaBytes.count) bytes")
  }
  return image
}

func decodePNG(_ data: Data) -> (width: Int, height: Int, rgba: [UInt8])? {
  guard
    let source = CGImageSourceCreateWithData(data as CFData, nil),
    let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
  else {
    return nil
  }
  let width = image.width
  let height = image.height
  var bytes = [UInt8](repeating: 0, count: width * height * 4)
  let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
  bytes.withUnsafeMutableBytes { buffer in
    guard
      let context = CGContext(
        data: buffer.baseAddress,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: bitmapInfo.rawValue
      )
    else {
      return
    }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
  }
  return (width, height, bytes)
}

func performExpectingError<T>(_ operation: () async throws -> T) async -> Error? {
  do {
    _ = try await operation()
    return nil
  } catch {
    return error
  }
}

final class EventLog {
  private(set) var entries: [String] = []

  func record(_ entry: String) {
    entries.append(entry)
  }
}
