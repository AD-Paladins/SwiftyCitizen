// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SwiftyCitizenNetworking",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "SwiftyCitizenNetworking", targets: ["SwiftyCitizenNetworking"])
    ],
    dependencies: [
        .package(path: "../SwiftyCitizenCore")
    ],
    targets: [
        .target(
            name: "SwiftyCitizenNetworking",
            dependencies: ["SwiftyCitizenCore"],
            path: "Sources/SwiftyCitizenNetworking"
        )
    ]
)
