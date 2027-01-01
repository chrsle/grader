// swift-tools-version: 6.0
import PackageDescription

// Everything that isn't a screen, StoreKit or the camera. Foundation only, so it builds
// and is tested on Linux too.
let package = Package(
    name: "GraderCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "GraderCore", targets: ["GraderCore"])],
    targets: [
        .target(name: "GraderCore"),
        .testTarget(name: "GraderCoreTests", dependencies: ["GraderCore"]),
    ]
)
