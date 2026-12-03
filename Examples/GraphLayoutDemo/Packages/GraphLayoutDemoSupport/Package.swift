// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "GraphLayoutDemoSupport",
    platforms: [.macOS(.v26), .iOS(.v26), .visionOS(.v26)],
    products: [
        .library(name: "GraphLayoutDemoSupport", targets: ["GraphLayoutDemoSupport"]),
    ],
    dependencies: [
        .package(name: "GraphLayout", path: "../../../.."),
    ],
    targets: [
        .target(
            name: "GraphLayoutDemoSupport",
            dependencies: [
                .product(name: "GraphLayout", package: "GraphLayout"),
            ]
        ),
        .testTarget(
            name: "GraphLayoutDemoSupportTests",
            dependencies: ["GraphLayoutDemoSupport"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
