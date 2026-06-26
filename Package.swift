// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ZeroTierStatus",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "ZeroTierStatusCore",
            targets: ["ZeroTierStatusCore"]
        ),
        .executable(
            name: "ZeroTierStatusApp",
            targets: ["ZeroTierStatusApp"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/swiftlang/swift-testing.git",
            revision: "swift-6.2-RELEASE"
        )
    ],
    targets: [
        .target(name: "ZeroTierStatusCore"),
        .executableTarget(
            name: "ZeroTierStatusApp",
            dependencies: ["ZeroTierStatusCore"]
        ),
        .testTarget(
            name: "ZeroTierStatusCoreTests",
            dependencies: [
                "ZeroTierStatusCore",
                .product(name: "Testing", package: "swift-testing")
            ]
        )
    ]
)
