// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VideoCalls",
    platforms: [.macOS(.v14)],
    targets: [
        // Provider catalog, link validation and settings. Everything testable lives here.
        .target(name: "VideoCallsCore"),
        // Settings window. The bundle tool wraps it in the .app.
        .executableTarget(name: "VideoCalls", dependencies: ["VideoCallsCore"]),
        // One binary, copied into one .appex per provider.
        .executableTarget(
            name: "VideoCallsExtension",
            dependencies: ["VideoCallsCore"],
            swiftSettings: [.unsafeFlags(["-application-extension"])],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]
        ),
        // Assembles, signs and verifies build/<app>.app. Run through `just build`.
        .executableTarget(name: "bundle", dependencies: ["VideoCallsCore"]),
        .testTarget(name: "VideoCallsCoreTests", dependencies: ["VideoCallsCore"]),
    ]
)
