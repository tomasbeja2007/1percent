// swift-tools-version:5.9
// Test harness for the app's model layer. Not the app: open OnePercent.xcodeproj
// at the repository root to build and run One Percent.
//
// Sources/OnePercentCore is a symlink to ../../OnePercent/Core, so these tests
// exercise exactly the files the app compiles. Run from this folder:
//   swift test
import PackageDescription

let package = Package(
    name: "OnePercentCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OnePercentCore", targets: ["OnePercentCore"]),
    ],
    targets: [
        .target(name: "OnePercentCore", path: "Sources/OnePercentCore"),
        .testTarget(name: "OnePercentCoreTests", dependencies: ["OnePercentCore"], path: "Tests/OnePercentCoreTests"),
    ]
)
