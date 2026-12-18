// swift-tools-version: 6.0
import Foundation
import PackageDescription

let rustLibrary = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("core/target/release").path

let package = Package(
    name: "MySTT",
    platforms: [.macOS(.v14)],
    targets: [
        .systemLibrary(name: "CSttCore", path: "Sources/CSttCore"),
        .executableTarget(
            name: "MySTT",
            dependencies: ["CSttCore"],
            linkerSettings: [.unsafeFlags(["-L", rustLibrary])]
        ),
    ],
    swiftLanguageModes: [.v5]
)
