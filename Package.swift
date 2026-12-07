// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MirrorQR",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "MirrorQR", targets: ["MirrorQR"]),
        .library(name: "MirrorQRCore", targets: ["MirrorQRCore"])
    ],
    targets: [
        .target(
            name: "MirrorQRCore",
            path: "Sources/MirrorQRCore"
        ),
        .executableTarget(
            name: "MirrorQR",
            dependencies: ["MirrorQRCore"],
            path: "Sources/MirrorQR"
        ),
        .testTarget(
            name: "MirrorQRCoreTests",
            dependencies: ["MirrorQRCore"],
            path: "Tests/MirrorQRCoreTests"
        )
    ]
)
