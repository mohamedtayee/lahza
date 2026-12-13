// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Lahza",
    platforms: [.macOS(.v14)],
    targets: [
        // Platform-independent logic: actions, prompts, the API client, geometry.
        .target(name: "LahzaCore"),
        // The menu bar app.
        .executableTarget(name: "Lahza", dependencies: ["LahzaCore"]),
        .testTarget(name: "LahzaCoreTests", dependencies: ["LahzaCore"]),
    ]
)
