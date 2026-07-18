// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "Steno",
    platforms: [
        .macOS("26.0")
    ],
    targets: [
        // Shell, views, and (later) feature modules. Kept separate from the
        // executable so it can be unit tested without the @main entry point.
        .target(
            name: "StenoCore"
        ),
        // Thin executable: the SwiftUI @main App that hosts StenoCore.
        .executableTarget(
            name: "Steno",
            dependencies: ["StenoCore"]
        ),
        .testTarget(
            name: "StenoTests",
            dependencies: ["StenoCore"]
        ),
    ]
)
