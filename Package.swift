// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LogConsoleKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "LogConsoleKit", targets: ["LogConsoleKit"])
    ],
    targets: [
        .target(name: "LogConsoleKit"),
        .testTarget(name: "LogConsoleKitTests", dependencies: ["LogConsoleKit"])
    ]
)
