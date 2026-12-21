// swift-tools-version: 5.10
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "LingvaKit",
    platforms: [.macOS(.v14), .iOS(.v14)],
    products: [
        .library(name: "LingvaKit", targets: ["LingvaKit"])
    ],
    targets: [
        .target(name: "LingvaKit"),
        .testTarget(name: "LingvaKitTests", dependencies: ["LingvaKit"])
    ]
)
