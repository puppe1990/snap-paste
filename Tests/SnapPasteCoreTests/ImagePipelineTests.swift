import Foundation
import SnapPasteCore
import Testing

@Suite("ImagePipeline")
struct ImagePipelineTests {
  @Test("encodes a valid PNG with the same dimensions and pixels")
  func encodeWithoutMirror() throws {
    let pixels: [UInt8] = [255, 0, 0, 255, 0, 0, 255, 255]
    let image = makeCGImage(width: 2, height: 1, rgbaBytes: pixels)
    let png = try ImagePipeline().clipboardPNG(from: image, mirrorHorizontally: false)
    #expect(Array(png.prefix(8)) == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    let decoded = try #require(decodePNG(png))
    #expect(decoded.width == 2 && decoded.height == 1)
    #expect(Array(decoded.rgba) == pixels)
  }

  @Test("mirrors rows horizontally")
  func mirror() throws {
    let pixels: [UInt8] = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255]
    let image = makeCGImage(width: 3, height: 1, rgbaBytes: pixels)
    let png = try ImagePipeline().clipboardPNG(from: image, mirrorHorizontally: true)
    let decoded = try #require(decodePNG(png))
    let expected: [UInt8] = [0, 0, 255, 255, 0, 255, 0, 255, 255, 0, 0, 255]
    #expect(Array(decoded.rgba) == expected)
  }

  @Test("seeded property: random images round-trip and mirror correctly")
  func seededProperty() throws {
    var rng = SeededRNG(seed: 31337)
    let pipeline = ImagePipeline()
    for _ in 0..<24 {
      let width = Int.random(in: 1...6, using: &rng)
      let height = Int.random(in: 1...4, using: &rng)
      var bytes = [UInt8](repeating: 0, count: width * height * 4)
      for pixel in 0..<(width * height) {
        bytes[pixel * 4 + 0] = UInt8.random(in: 0...255, using: &rng)
        bytes[pixel * 4 + 1] = UInt8.random(in: 0...255, using: &rng)
        bytes[pixel * 4 + 2] = UInt8.random(in: 0...255, using: &rng)
        bytes[pixel * 4 + 3] = 255
      }
      let image = makeCGImage(width: width, height: height, rgbaBytes: bytes)
      let straight = try #require(
        decodePNG(try pipeline.clipboardPNG(from: image, mirrorHorizontally: false)))
      #expect(straight.width == width && straight.height == height)
      #expect(straight.rgba == bytes)

      let mirrored = try #require(
        decodePNG(try pipeline.clipboardPNG(from: image, mirrorHorizontally: true)))
      var expected = bytes
      for row in 0..<height {
        for column in 0..<width {
          let source = (row * width + column) * 4
          let destination = (row * width + (width - 1 - column)) * 4
          expected[destination..<(destination + 4)] = bytes[source..<(source + 4)]
        }
      }
      #expect(mirrored.rgba == expected)
    }
  }
}
