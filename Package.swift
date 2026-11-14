// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "foni",
    platforms: [.macOS(.v26)],
    dependencies: [
        // traits: [] keeps only speech recognition (no text-to-speech, no diarization).
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.3", traits: [])
    ],
    targets: [
        .executableTarget(
            name: "foni",
            dependencies: [.product(name: "FluidAudio", package: "FluidAudio")],
            path: "Sources/foni",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
