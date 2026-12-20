import AppKit

let outputDirectory = CommandLine.arguments.dropFirst().first ?? "AppIcon.iconset"

let renditions: [(name: String, size: Int)] = [
  ("icon_16x16", 16),
  ("icon_16x16@2x", 32),
  ("icon_32x32", 32),
  ("icon_32x32@2x", 64),
  ("icon_128x128", 128),
  ("icon_128x128@2x", 256),
  ("icon_256x256", 256),
  ("icon_256x256@2x", 512),
  ("icon_512x512", 512),
  ("icon_512x512@2x", 1024),
]

func makeSymbol(size: CGFloat) -> NSImage? {
  let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
  guard
    let symbol = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: nil)?
      .withSymbolConfiguration(configuration)
  else {
    return nil
  }
  let tinted = NSImage(size: symbol.size)
  tinted.lockFocus()
  symbol.draw(in: NSRect(origin: .zero, size: symbol.size))
  NSColor.white.setFill()
  NSRect(origin: .zero, size: symbol.size).fill(using: .sourceAtop)
  tinted.unlockFocus()
  return tinted
}

func render(size: Int) -> NSBitmapImageRep? {
  guard
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil,
      pixelsWide: size,
      pixelsHigh: size,
      bitsPerSample: 8,
      samplesPerPixel: 4,
      hasAlpha: true,
      isPlanar: false,
      colorSpaceName: .deviceRGB,
      bytesPerRow: 0,
      bitsPerPixel: 0
    ),
    let context = NSGraphicsContext(bitmapImageRep: bitmap)
  else {
    return nil
  }
  let side = CGFloat(size)
  let inset = side * 0.055
  let tile = NSRect(x: inset, y: inset, width: side - inset * 2, height: side - inset * 2)
  let corner = tile.width * 0.225

  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  let path = NSBezierPath(roundedRect: tile, xRadius: corner, yRadius: corner)
  NSGradient(colors: [
    NSColor(calibratedRed: 1.0, green: 0.45, blue: 0.36, alpha: 1),
    NSColor(calibratedRed: 0.91, green: 0.16, blue: 0.45, alpha: 1),
  ])?.draw(in: path, angle: -55)

  if let symbol = makeSymbol(size: tile.width * 0.44) {
    let symbolRect = NSRect(
      x: tile.midX - symbol.size.width / 2,
      y: tile.midY - symbol.size.height / 2,
      width: symbol.size.width,
      height: symbol.size.height
    )
    symbol.draw(in: symbolRect, from: .zero, operation: .sourceOver, fraction: 1)
  }
  NSGraphicsContext.restoreGraphicsState()
  return bitmap
}

try FileManager.default.createDirectory(
  atPath: outputDirectory, withIntermediateDirectories: true)
for rendition in renditions {
  guard
    let bitmap = render(size: rendition.size),
    let png = bitmap.representation(using: .png, properties: [:])
  else {
    fatalError("Could not render \(rendition.name) at \(rendition.size)px")
  }
  let path = "\(outputDirectory)/\(rendition.name).png"
  try png.write(to: URL(fileURLWithPath: path))
}
print("Rendered \(renditions.count) icon renditions into \(outputDirectory)")
