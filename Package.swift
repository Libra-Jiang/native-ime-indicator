// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "NativeIMEIndicator",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "IMEIndicatorCore", targets: ["IMEIndicatorCore"]),
        .executable(name: "NativeIMEIndicator", targets: ["NativeIMEIndicator"])
    ],
    targets: [
        .target(name: "IMEIndicatorCore"),
        .executableTarget(
            name: "NativeIMEIndicator",
            dependencies: ["IMEIndicatorCore"]
        ),
        .executableTarget(
            name: "CoreTests",
            dependencies: ["IMEIndicatorCore"],
            path: "Tests/IMEIndicatorCoreTests"
        )
    ]
)
