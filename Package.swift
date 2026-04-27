// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Tunnelist",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Tunnelist", targets: ["Tunnelist"])
    ],
    targets: [
        .executableTarget(
            name: "Tunnelist",
            path: "Sources/Tunnelist"
        )
    ]
)
