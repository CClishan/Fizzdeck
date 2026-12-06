// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FizzDeck",
    platforms: [
        .macOS("26.0"),
    ],
    products: [
        .executable(name: "FizzDeck", targets: ["FizzDeck"]),
        .executable(name: "fizzdeck-mcp", targets: ["FizzDeckMCP"]),
    ],
    targets: [
        .target(name: "FizzDeckContext"),
        .executableTarget(name: "FizzDeckMCP", dependencies: ["FizzDeckContext"]),
        .executableTarget(
            name: "FizzDeck",
            dependencies: ["FizzDeckContext"],
            path: "Sources/FizzDeck",
            resources: [
                .copy("../../Resources/Icons/Models"), .copy("../../Resources/Icons/Tools"),
                .copy("../../Resources/Icons/Product"),
                .copy("../../Resources/Mascot"),
                .copy("../../Resources/FizzDeck_logo_light.svg"), .copy("../../Resources/FizzDeck_logo_dark.svg"),
                .copy("../../Resources/DiscoveryScanLogo.usdz"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
        .testTarget(
            name: "FizzDeckTests",
            dependencies: ["FizzDeck", "FizzDeckContext"],
            path: "Tests/FizzDeckTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
