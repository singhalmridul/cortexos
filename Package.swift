// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CortexOS",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "ObserverEngine",
            targets: ["ObserverEngine"]
        ),
        .executable(
            name: "CortexApp",
            targets: ["CortexApp"]
        ),
        .library(
            name: "Layer1_ObserverEngine",
            targets: ["Layer1_ObserverEngine"]
        ),
        .library(
            name: "Layer2_DataEngine",
            targets: ["Layer2_DataEngine"]
        ),
        .library(
            name: "Layer3_UnderstandingEngine",
            targets: ["Layer3_UnderstandingEngine"]
        ),
        .library(
            name: "CortexCore",
            targets: ["CortexCore"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "0.9.0")
    ],
    targets: [
        .target(
            name: "CortexCore",
            dependencies: [],
            path: "Sources/CortexCore"
        ),
        .target(
            name: "Layer2_DataEngine",
            dependencies: [
                "CortexCore"
            ],
            path: "Sources/Layer2_DataEngine"
        ),
        .target(
            name: "Layer3_UnderstandingEngine",
            dependencies: [
                "CortexCore",
                "Layer2_DataEngine"
            ],
            path: "Sources/Layer3_UnderstandingEngine"
        ),
        .target(
            name: "Layer1_ObserverEngine",
            dependencies: [
                "CortexCore",
                "Layer2_DataEngine",
                .product(name: "WhisperKit", package: "WhisperKit")
            ],
            path: "Sources/Layer1_ObserverEngine",
            exclude: ["Resources/Info.plist"]
        ),
        .executableTarget(
            name: "ObserverEngine",
            dependencies: [
                "Layer1_ObserverEngine",
                "Layer2_DataEngine",
                "Layer3_UnderstandingEngine",
                "CortexCore"
            ],
            path: "Sources/ObserverEngine",
            exclude: ["Info.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/ObserverEngine/Info.plist"
                ])
            ]
        ),
        .executableTarget(
            name: "CortexApp",
            dependencies: [
                "Layer1_ObserverEngine",
                "Layer2_DataEngine",
                "Layer3_UnderstandingEngine",
                "CortexCore"
            ],
            path: "Sources/CortexApp",
            exclude: ["Info.plist"],
            resources: [
                .copy("Resources")
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/CortexApp/Info.plist"
                ])
            ]
        ),
        .testTarget(
            name: "CortexCoreTests",
            dependencies: ["CortexCore", "Layer2_DataEngine", "Layer3_UnderstandingEngine"],
            path: "Tests/CortexCoreTests"
        )
    ]
)
