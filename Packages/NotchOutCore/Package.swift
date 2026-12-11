// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NotchOutCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "NotchOutCore", targets: ["NotchOutCore"])],
    targets: [
        .target(name: "NotchOutCore", resources: [.process("Resources")]),
        .testTarget(name: "NotchOutCoreTests", dependencies: ["NotchOutCore"]),
    ]
)
