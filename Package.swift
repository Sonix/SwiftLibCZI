// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "SwiftLibCZI",
    platforms: [.macOS(.v13)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "SwiftLibCZI",
            targets: ["SwiftLibCZI", "CLibCZI"]
        ),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "SwiftLibCZI",
            dependencies: ["CLibCZI"],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .interoperabilityMode(.Cxx)
            ],
        ),
        .binaryTarget(
            name: "CLibCZI",
            path: "../libCZI/xcframeworks/CLibCZI.xcframework"),
        
        .testTarget(
            name: "SwiftLibCZITests",
            dependencies: ["SwiftLibCZI"],
            resources: [
                .copy("rgbcube.czi")
            ],
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
                .interoperabilityMode(.Cxx)
            ],
        ),
    ]
)
