// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MacSpeak",
    defaultLocalization: "es",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(
            name: "MacSpeakCore",
            targets: ["MacSpeakCore"]
        ),
        .executable(
            name: "MacSpeakApp",
            targets: ["MacSpeakApp"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", from: "1.2.0")
    ],
    targets: [
        .target(
            name: "CSherpaOnnx",
            path: "Sources/CSherpaOnnx",
            publicHeadersPath: "include"
        ),
        .target(
            name: "MacSpeakCore",
            dependencies: [
                "CSherpaOnnx",
                .product(name: "WhisperKit", package: "argmax-oss-swift")
            ],
            path: "Sources/MacSpeakCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("Security"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("Speech")
            ]
        ),
        .executableTarget(
            name: "MacSpeakApp",
            dependencies: ["MacSpeakCore"],
            path: "Sources/MacSpeakApp",
            resources: [
                .process("Resources")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "MacSpeakTests",
            dependencies: ["MacSpeakCore"],
            path: "Tests/MacSpeakTests"
        )
    ]
)
