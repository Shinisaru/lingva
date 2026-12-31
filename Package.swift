// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "LingvaKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LingvaKit", targets: ["LingvaKit"]),
        .library(name: "LingvaGenerator", targets: ["LingvaGenerator"]),
        .executable(name: "lingva", targets: ["lingva"])
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.21")
    ],
    targets: [
        .target(
            name: "LingvaKit",
            path: "LingvaKit"
        ),
        .target(
            name: "LingvaGenerator",
            dependencies: ["LingvaKit", .product(name: "ZIPFoundation", package: "ZIPFoundation")]
        ),
        .executableTarget(name: "lingva", dependencies: ["LingvaGenerator"]),
        .target(
            name: "GeneratorFixtures",
            dependencies: ["LingvaGenerator"],
            path: "Tests/GeneratorFixtures"
        ),
        .testTarget(name: "LingvaGeneratorTests", dependencies: ["LingvaGenerator", "GeneratorFixtures"]),
        .testTarget(name: "LingvaCLITests", dependencies: ["lingva", "LingvaGenerator", "GeneratorFixtures"]),
        .testTarget(
            name: "LingvaKitTests",
            dependencies: ["LingvaKit"],
            path: "Tests/LingvaKitTests",
            resources: [.copy("Fixtures/LegacyConfiguration"), .copy("Fixtures/Schema25")]
        )
    ],
    swiftLanguageModes: [.v6]
)
