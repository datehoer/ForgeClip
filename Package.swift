// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "ForgeClip",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ForgeClipCore", targets: ["ForgeClipCore"]),
        .executable(name: "ForgeClipApp", targets: ["ForgeClipApp"]),
        .executable(name: "forgeclip", targets: ["forgeclip"])
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.5.0"),
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts.git", .upToNextMinor(from: "1.15.0"))
    ],
    targets: [
        .target(
            name: "ForgeClipCore",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift")
            ]
        ),
        .target(name: "ForgeClipAppSupport", dependencies: ["ForgeClipCore"]),
        .executableTarget(
            name: "ForgeClipApp",
            dependencies: [
                "ForgeClipCore",
                "ForgeClipAppSupport",
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts")
            ],
            resources: [.copy("MenuAssets"), .copy("StudioAssets")]
        ),
        .executableTarget(name: "forgeclip", dependencies: ["ForgeClipCore"]),
        .testTarget(name: "ForgeClipCaptureTests", dependencies: ["ForgeClipApp", "ForgeClipCore", "ForgeClipAppSupport"]),
        .testTarget(
            name: "ForgeClipCoreTests",
            dependencies: ["ForgeClipCore", "ForgeClipAppSupport"]
        )
    ]
)
