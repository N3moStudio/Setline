// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "Setline",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "SetlineCore", targets: ["SetlineCore"])],
  targets: [
    .target(name: "SetlineCore", path: "Sources/Core"),
    .testTarget(name: "CoreTests", dependencies: ["SetlineCore"], path: "Tests/CoreTests"),
  ]
)
