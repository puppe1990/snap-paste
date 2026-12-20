// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "SnapPaste",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "SnapPasteCore", targets: ["SnapPasteCore"]),
    .executable(name: "SnapPaste", targets: ["SnapPaste"]),
  ],
  dependencies: [
    .package(url: "https://github.com/vadymmarkov/Fakery", from: "5.1.0")
  ],
  targets: [
    .target(name: "SnapPasteCore"),
    .executableTarget(name: "SnapPaste", dependencies: ["SnapPasteCore"]),
    .testTarget(
      name: "SnapPasteCoreTests",
      dependencies: [
        "SnapPasteCore",
        .product(name: "Fakery", package: "Fakery"),
      ]
    ),
  ]
)
