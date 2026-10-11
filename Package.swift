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
        .executable(
            name: "CortexApp",
            targets: ["CortexApp"]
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
            path: "Sources/CortexObserver",
            exclude: ["Info.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/CortexObserver/Info.plist"
                ])
            ]
        ),
        .executableTarget(
            name: "CortexApp",
            dependencies: ["CortexCore"],
            path: "Sources/CortexApp"
        ),
        .testTarget(
            name: "CortexCoreTests",
            dependencies: ["CortexCore"],
            path: "Tests/CortexCoreTests"
        )
    ]
)
