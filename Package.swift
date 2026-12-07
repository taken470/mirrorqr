// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DroidQR",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DroidQR", targets: ["DroidQR"]),
        .library(name: "DroidQRCore", targets: ["DroidQRCore"])
    ],
    targets: [
        .target(
            name: "DroidQRCore",
            path: "Sources/DroidQRCore"
        ),
        .executableTarget(
            name: "DroidQR",
            dependencies: ["DroidQRCore"],
            path: "Sources/DroidQR"
        ),
        .testTarget(
            name: "DroidQRCoreTests",
            dependencies: ["DroidQRCore"],
            path: "Tests/DroidQRCoreTests"
        )
    ]
)
