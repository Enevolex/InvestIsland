// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BorsaIsland",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "BorsaIslandCore",
            targets: ["BorsaIslandCore"]
        ),
        .executable(
            name: "BorsaIsland",
            targets: ["BorsaIsland"]
        ),
        .executable(
            name: "BorsaIslandSelfTest",
            targets: ["BorsaIslandSelfTest"]
        )
    ],
    targets: [
        .target(
            name: "BorsaIslandCore",
            path: "Sources/BorsaIslandCore"
        ),
        .executableTarget(
            name: "BorsaIsland",
            dependencies: ["BorsaIslandCore"],
            path: "Sources/BorsaIsland"
        ),
        .executableTarget(
            name: "BorsaIslandSelfTest",
            dependencies: ["BorsaIslandCore"],
            path: "Sources/BorsaIslandSelfTest"
        )
    ]
)
