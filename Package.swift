// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CortexOS",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "CortexObserver",
            targets: ["CortexObserver"]
        ),
        .library(
            name: "CortexCore",
            targets: ["CortexCore"]
        )
    ],
    targets: [
        .target(
            name: "CortexCore",
            dependencies: [],
            path: "Sources/CortexCore"
        ),
        .executableTarget(
            name: "CortexObserver",
            dependencies: ["CortexCore"],
            path: "Sources/CortexObserver"
        ),
        .testTarget(
            name: "CortexCoreTests",
            dependencies: ["CortexCore"],
            path: "Tests/CortexCoreTests"
        )
    ]
)
