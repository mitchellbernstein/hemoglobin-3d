// swift-tools-version: 5.10
// HemoglobinMetal: Native Swift + Metal 3.x host for Hemoglobin-3D (Blood core engine).
//
// Setup:
//   1. Run `./scripts/build_xcframework.sh` (or `./scripts/build_xcframework.sh --macos-only`
//      for fast macOS-only iteration) to compile Blood staticlibs via:
//        blood build --release --emit staticlib --emit-header ...
//      and package `Frameworks/HemoglobinCore.xcframework`.
//   2. Build or open in Xcode / SwiftPM:
//        swift build -c release
//        swift run -c release MeadowDemo
//
// Optional local staticlib override:
//   If you prefer linking a raw `libhemoglobin.a` without packaging an XCFramework, replace
//   `.binaryTarget(name: "HemoglobinCore", ...)` and its dependency in `HemoglobinMetal` with:
//     linkerSettings: [
//         .unsafeFlags(["-LFrameworks/macos-arm64"]),
//         .linkedLibrary("hemoglobin"),
//     ]

import PackageDescription

let package = Package(
    name: "HemoglobinMetal",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "HemoglobinMetal",
            targets: ["HemoglobinMetal"]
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
            name: "HemoglobinCore",
            path: "Frameworks/HemoglobinCore.xcframework"
        ),

        // C11 module wrapper exposing `generated/hemo.h` and `generated/hemo_types.h`
        // to Swift with exact `_Static_assert` layout verification.
        .target(
            name: "CHemoglobin",
            path: "Sources/CHemoglobin",
            publicHeadersPath: "include"
        ),

        // Zero-allocation Swift + Metal 3.x rendering host and SwiftUI onboarding view.
        .target(
            name: "HemoglobinMetal",
            dependencies: [
                "CHemoglobin",
                "HemoglobinCore",
            ],
            path: "Sources/HemoglobinMetal",
            resources: [
                // Copied verbatim so both Xcode (`default.metallib`) and CLI `swift build`
                // (runtime MSL compilation with safe math mode) work seamlessly.
                .copy("Shaders/HemoglobinShaders.metal"),
            ],
            linkerSettings: [
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("AppKit", .when(platforms: [.macOS])),
                .linkedFramework("UIKit", .when(platforms: [.iOS])),
            ]
        ),

        // Cross-platform SwiftUI demo app launching `HemoglobinOnboardingView`.
        .executableTarget(
            name: "MeadowDemo",
            dependencies: ["HemoglobinMetal"],
            path: "Examples",
            sources: ["MeadowDemoApp.swift"]
        ),
    ]
)
