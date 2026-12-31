// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "G04Client",
    platforms: [.macOS(.v14)],
    dependencies: [.package(name: "LingvaWorkspace", path: "../../..")],
    targets: [
        .executableTarget(
            name: "G04Client",
            dependencies: [.product(name: "LingvaGenerator", package: "LingvaWorkspace")],
            resources: [.copy("Fixtures")]
        )
    ],
    swiftLanguageModes: [.v6]
)
