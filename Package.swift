// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Meda",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "MedaCore"),
        .executableTarget(name: "Meda", dependencies: ["MedaCore"], swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "MedaCoreTests", dependencies: ["MedaCore"])
    ]
)
