// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Meda",
    platforms: [.macOS(.v26)],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1")],
    targets: [
        .target(name: "MedaCore"),
        .executableTarget(name: "Meda", dependencies: ["MedaCore", .product(name: "Sparkle", package: "Sparkle")],
                          swiftSettings: [.defaultIsolation(MainActor.self)],
                          // Dove costruisci.sh mette Sparkle.framework.
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]),
        .testTarget(name: "MedaCoreTests", dependencies: ["MedaCore"])
    ]
)
