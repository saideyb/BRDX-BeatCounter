// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "BRDXBeatCounter",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "BRDXBeatCounter",
            path: "Sources/BRDXBeatCounter"
        )
    ]
)
