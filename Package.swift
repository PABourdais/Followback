// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FollowBack",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FollowCore"),
        .executableTarget(name: "FollowBack", dependencies: ["FollowCore"]),
        .testTarget(name: "FollowCoreTests", dependencies: ["FollowCore"]),
    ]
)
