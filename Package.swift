// swift-tools-version: 6.2

import CompilerPluginSupport
import PackageDescription

let mainActorSettings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "Daikoku",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "Daikoku", targets: ["Daikoku"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "602.0.0"..<"700.0.0"),
    ],
    targets: [
        .target(
            name: "Daikoku",
            dependencies: ["DaikokuMacros"],
            swiftSettings: mainActorSettings
        ),
        .macro(
            name: "DaikokuMacros",
            dependencies: [
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
            ]
        ),
        .testTarget(name: "DaikokuTests", dependencies: ["Daikoku"], swiftSettings: mainActorSettings),
        .testTarget(
            name: "DaikokuMacrosTests",
            dependencies: [
                "DaikokuMacros",
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax"),
            ]
        ),
    ]
)
