// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "RayoCore", platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "RayoCore", targets: ["RayoCore"])],
    targets: [.target(name: "RayoCore"), .testTarget(name: "RayoCoreTests", dependencies: ["RayoCore"])])
