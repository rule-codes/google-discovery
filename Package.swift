// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "google-discovery",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Google Discovery", targets: ["Google Discovery"]),
        .library(name: "Google Discovery Command", targets: ["Google Discovery Command"]),
    ],
    traits: [
        .trait(
            name: "Command",
            description: "Google Discovery Command: the command with which a vendor's package turns its discovery document into OpenAPI"
        )
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/google-publications", branch: "main"),
        .package(url: "https://github.com/rule-codes/openapi", branch: "main"),
        .package(url: "https://github.com/rule-codes/command", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main"),
    ],
    targets: [
        .target(
            name: "Google Discovery",
            dependencies: [
                .product(name: "Google", package: "google-publications"),
                .product(name: "OpenAPI", package: "openapi"),
            ]
        ),
        .target(
            name: "Google Discovery Command",
            dependencies: [
                .target(name: "Google Discovery"),
                .product(name: "Command", package: "command", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Google Discovery Tests",
            dependencies: [
                .target(name: "Google Discovery"),
                .product(name: "OpenAPI Interface", package: "openapi"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
