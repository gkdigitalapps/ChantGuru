// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ChantGuruCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "ChantGuruCore", targets: ["ChantGuruCore"])],
    targets: [
        .target(name: "ChantGuruCore"),
        .testTarget(name: "ChantGuruCoreTests", dependencies: ["ChantGuruCore"])
    ]
)
