// swift-tools-version: 5.10
// CrimsonMetal: Native Swift + Metal 3.x host for Crimson3D (Blood core engine).
//
// Setup:
//   1. Run `./scripts/build_xcframework.sh` (or `./scripts/build_xcframework.sh --macos-only`
//      for fast macOS-only iteration) to compile Blood staticlibs via:
//        blood build crimson --release --emit staticlib --emit-header ...
//      and package `Frameworks/CrimsonCore.xcframework`.
//   2. Build or open in Xcode / SwiftPM:
//        swift build
//        swift run MeadowDemo
//
// Optional local staticlib override:
//   If you prefer linking a raw `libcrimson.a` without packaging an XCFramework, replace
//   `.binaryTarget(name: "CrimsonCore", ...)` and its dependency in `CrimsonMetal` with:
//     linkerSettings: [
//         .unsafeFlags(["-LFrameworks/macos-arm64"]),
//         .linkedLibrary("crimson"),
//     ]

import PackageDescription

let package = Package(
    name: "CrimsonMetal",
    platforms: [
        .macOS(.v15),
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "CrimsonMetal",
            targets: ["CrimsonMetal"]
        ),
        .executable(
            name: "MeadowDemo",
            targets: ["MeadowDemo"]
        ),
    ],
    targets: [
        // Prebuilt multi-platform Blood staticlib bundle (macos-arm64, ios-arm64, ios-sim-arm64)
        // produced by `apple/scripts/build_xcframework.sh`.
        .binaryTarget(
            name: "CrimsonCore",
            path: "Frameworks/CrimsonCore.xcframework"
        ),

        // C11 module wrapper exposing `generated/crimson.h` and `generated/crimson_types.h`
        // to Swift with exact `_Static_assert` layout verification.
        .target(
            name: "CCrimson",
            path: "Sources/CCrimson",
            publicHeadersPath: "include"
        ),

        // Zero-allocation Swift + Metal 3.x rendering host and SwiftUI onboarding view.
        .target(
            name: "CrimsonMetal",
            dependencies: [
                "CCrimson",
                "CrimsonCore",
            ],
            path: "Sources/CrimsonMetal",
            resources: [
                // Copied verbatim so both Xcode (`default.metallib`) and CLI `swift build`
                // (runtime MSL compilation with safe math mode) work seamlessly.
                .copy("Shaders/CrimsonShaders.metal"),
            ],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AppKit", .when(platforms: [.macOS])),
                .linkedFramework("UIKit", .when(platforms: [.iOS])),
            ]
        ),

        // Cross-platform SwiftUI demo app launching `CrimsonOnboardingView`.
        .executableTarget(
            name: "MeadowDemo",
            dependencies: ["CrimsonMetal"],
            path: "Examples",
            sources: ["MeadowDemoApp.swift"]
        ),
    ]
)
