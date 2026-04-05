// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "SpeakAudio",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SpeakAudio", targets: ["SpeakAudio"])
    ],
    dependencies: [
        .package(url: "https://github.com/MrKai77/DynamicNotchKit", from: "1.0.0")
    ],
    targets: [
        .executableTarget(
            name: "SpeakAudio",
            dependencies: [
                .product(name: "DynamicNotchKit", package: "DynamicNotchKit")
            ],
            exclude: [
                "CLAUDE.md",
                "App/CLAUDE.md",
                "Audio/CLAUDE.md",
                "Input/CLAUDE.md",
                "LLM/CLAUDE.md",
                "Overlay/CLAUDE.md",
                "Settings/CLAUDE.md",
                "Support/CLAUDE.md"
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Carbon"),
                .linkedFramework("Speech"),
                .linkedFramework("SwiftUI")
            ]
        )
    ]
)
