// swift-tools-version:5.9
// Runs the app's pure core (OnePercent/Core, symlinked into Sources) as a
// standalone package so MomentumEngine is unit-tested without a simulator:
//   cd CoreTests && swift test
import PackageDescription

let package = Package(
    name: "OnePercentCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(name: "OnePercentCore", path: "Sources/OnePercentCore"),
        .testTarget(name: "OnePercentCoreTests", dependencies: ["OnePercentCore"])
    ]
)
