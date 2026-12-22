// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GMK67",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "GMK67",
            path: "Sources/GMK67"
        )
    ]
)
