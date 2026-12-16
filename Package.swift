// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Moge",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MogeCore"),
        .executableTarget(name: "Moge", dependencies: ["MogeCore"]),
        .testTarget(name: "MogeCoreTests", dependencies: ["MogeCore"]),
    ]
)
