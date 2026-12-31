// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "G05Client",
    platforms: [.macOS(.v14)],
    dependencies: [.package(name: "LingvaWorkspace", path: "../../..")],
    targets: [
        .executableTarget(
            name: "G05Client",
            dependencies: [.product(name: "LingvaGenerator", package: "LingvaWorkspace")]
        )
    ],
    swiftLanguageModes: [.v6]
)
