// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Nonstop",
    platforms: [.macOS("26.0")],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.0")],
    targets: [
        .target(name: "NonstopCore"),
        .target(name: "NonstopHelperKit", dependencies: ["NonstopCore"]),
        .executableTarget(name: "Nonstop", dependencies: ["NonstopCore", .product(name: "Sparkle", package: "Sparkle")]),
        .executableTarget(name: "NonstopHelper", dependencies: ["NonstopCore", "NonstopHelperKit"]),
        .executableTarget(name: "nonstopctl", dependencies: ["NonstopCore"]),
        .testTarget(name: "NonstopTests", dependencies: ["Nonstop", "NonstopCore"]),
        .testTarget(name: "NonstopHelperTests", dependencies: ["Nonstop", "NonstopCore", "NonstopHelperKit"]),
        .testTarget(name: "NonstopCommandLineTests", dependencies: ["nonstopctl", "NonstopCore"]),
    ]
)
