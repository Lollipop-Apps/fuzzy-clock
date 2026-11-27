// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "FuzzyClock",
    defaultLocalization: "de",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "FuzzyClock",
            path: "Sources/FuzzyClock",
            resources: [.copy("Resources")]
        ),
        .testTarget(
            name: "FuzzyClockTests",
            dependencies: ["FuzzyClock"],
            path: "Tests/FuzzyClockTests"
        )
    ]
)
