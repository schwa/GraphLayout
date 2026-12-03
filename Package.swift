// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "GraphLayout",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .library(name: "GraphLayout", targets: ["GraphLayout"]),
    ],
    targets: [
        .target(name: "GraphLayout"),
        .testTarget(name: "GraphLayoutTests", dependencies: ["GraphLayout"]),
    ]
)