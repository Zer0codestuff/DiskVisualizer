// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "DiskVisualizer",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DiskVisualizer", targets: ["DiskVisualizer"]),
        .library(name: "DiskVisualizerCore", targets: ["DiskVisualizerCore"])
    ],
    targets: [
        .target(name: "DiskVisualizerCore"),
        .executableTarget(
            name: "DiskVisualizer",
            dependencies: ["DiskVisualizerCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Charts")
            ]
        ),
        .testTarget(
            name: "DiskVisualizerCoreTests",
            dependencies: ["DiskVisualizerCore"]
        )
    ]
)
