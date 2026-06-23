// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "onfly-fixly",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.0.0")
    ],
    targets: [
        .executableTarget(
            name: "onfly-fixly",
            dependencies: [
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts")
            ],
            path: "Sources/onfly-fixly"
        ),
        .testTarget(
            name: "onfly-fixlyTests",
            dependencies: ["onfly-fixly"],
            path: "Tests/onfly-fixlyTests"
        )
    ]
)
