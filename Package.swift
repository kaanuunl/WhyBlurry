// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WhyBlurry",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "WhyBlurryCore"),
        .executableTarget(name: "WhyBlurry", dependencies: ["WhyBlurryCore"]),
        .testTarget(name: "WhyBlurryCoreTests", dependencies: ["WhyBlurryCore"]),
    ]
)
