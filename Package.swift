// swift-tools-version:5.9
// The app's model layer as a plain Swift package, so the habit logic, award
// rules and sunrise math can be built and tested anywhere (`swift test`),
// including without Xcode. The Xcode app target compiles the same files.
import PackageDescription

let package = Package(
    name: "OnePercentCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OnePercentCore", targets: ["OnePercentCore"]),
    ],
    targets: [
        .target(name: "OnePercentCore", path: "OnePercent/Core"),
        .testTarget(name: "OnePercentCoreTests", dependencies: ["OnePercentCore"], path: "Tests/OnePercentCoreTests"),
    ]
)
