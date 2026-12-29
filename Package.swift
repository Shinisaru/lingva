// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "LingvaKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LingvaKit", targets: ["LingvaKit"])
    ],
    targets: [
        .target(
            name: "LingvaKit", 
            path: "LingvaKit"
        ),
        .testTarget(
            name: "LingvaKitTests",
            dependencies: ["LingvaKit"],
            path: "Tests/LingvaKitTests",
            resources: [.copy("Fixtures/LegacyConfiguration"), .copy("Fixtures/Schema25")]
        )
    ],
    swiftLanguageModes: [.v6]
)
