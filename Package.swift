// swift-tools-version: 6.2

import PackageDescription

var traits: Set<Trait> = [
    .trait(
        name: "Reloading",
        description: "Adds support for reloading file provider variants, such as ReloadingOCIConfigProvider."
    )
]

// Disabled by default.
traits.insert(.default(enabledTraits: []))

let package = Package(
    name: "swift-configuration-ociconfig",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
        .watchOS(.v11),
        .tvOS(.v18),
        .visionOS(.v2),
    ],
    products: [
        .library(
            name: "ConfigurationOCIConfig",
            targets: ["ConfigurationOCIConfig"]
        )
    ],
    traits: traits,
    dependencies: [
        .package(
            url: "https://github.com/apple/swift-configuration.git",
            from: "1.0.0",
            traits: [
                .defaults,
                .trait(name: "Reloading", condition: .when(traits: ["Reloading"])),
            ]
        ),

        // Added explicitly as a workaround for https://github.com/apple/swift-configuration/issues/89
        .package(url: "https://github.com/apple/swift-metrics", from: "2.7.0"),
    ],
    targets: [
        .target(
            name: "ConfigurationOCIConfig",
            dependencies: [
                .product(name: "Configuration", package: "swift-configuration"),

                // Added explicitly as a workaround for https://github.com/apple/swift-configuration/issues/89
                .product(name: "Metrics", package: "swift-metrics"),
            ]
        ),
        .testTarget(
            name: "ConfigurationOCIConfigTests",
            dependencies: [
                "ConfigurationOCIConfig",
                .product(name: "ConfigurationTesting", package: "swift-configuration"),
            ],
            resources: [
                .copy("Resources")
            ]
        ),
    ]
)
