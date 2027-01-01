// swift-tools-version: 6.1
//
//  File:      Package.swift
//  Created:   2026-06-08
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  SwiftPM manifest for SiliconScope. Builds CIOReport (private-API C
//             shim), SiliconScopeCore (sudoless data layer, no UI), SiliconScopeFleet (the
//             receiving half of Fleet, and what the dashboard reads) and SiliconScopeUI (the design and
//             the dashboard), both for macOS and iOS, sscope-cli (verification), and the SiliconScope
//             SwiftUI app. The iPhone and iPad app is an Xcode project in ios/ that uses this package.
//  Notes:     IOReport has no SDK stub, so the final binary links with
//             -undefined dynamic_lookup; symbols resolve at runtime via dyld.
//             Only SiliconScopeFleet and SiliconScopeUI build for iOS. iOS 15 is the floor so that a retired
//             iPhone 6s can serve as a monitor; everything else here is macOS only.
//
import PackageDescription

let package = Package(
    name: "SiliconScope",
    platforms: [.macOS(.v14), .iOS(.v15)],
    products: [
        .library(name: "SiliconScopeCore", targets: ["SiliconScopeCore"]),
        .library(name: "SiliconScopeFleet", targets: ["SiliconScopeFleet"]),
        .library(name: "SiliconScopeUI", targets: ["SiliconScopeUI"]),
        .executable(name: "sscope-cli", targets: ["sscope-cli"]),
        .executable(name: "sscope-agent-mac", targets: ["sscope-agent-mac"]),
        .executable(name: "SiliconScope", targets: ["SiliconScope"]),
    ],
    dependencies: [
        // Auto-update for the self-distributed (non-App-Store) app.
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0"),
    ],
    targets: [
        // Private IOReport declarations exposed to Swift.
        .target(name: "CIOReport"),

        // The receiving half of Fleet: wire types, transport, pairing, discovery, polling. And the values
        // and verdicts a dashboard shows, wherever they were measured. Shared with the iPhone and iPad
        // app, so nothing macOS-only and no measuring code. Must NOT import SwiftUI.
        .target(name: "SiliconScopeFleet"),

        // What both apps draw with: the design, the cards and the dashboard. SwiftUI, and no measuring code.
        .target(name: "SiliconScopeUI", dependencies: ["SiliconScopeFleet"]),

        // Sudoless data layer. Must NOT import SwiftUI.
        .target(
            name: "SiliconScopeCore",
            dependencies: ["CIOReport", "SiliconScopeFleet"]
        ),

        // Terminal verification tool for the data layer.
        .executableTarget(
            name: "sscope-cli",
            dependencies: ["SiliconScopeCore"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"]),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("IOKit"),
            ]
        ),

        // Headless fleet agent for this Mac (launchd). Samples via Core's SystemSampler and serves
        // FleetAgentServer — same data + transport as the app's "Share this Mac" mode, no GUI.
        .executableTarget(
            name: "sscope-agent-mac",
            dependencies: ["SiliconScopeCore"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"]),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("IOKit"),
            ]
        ),

        // SwiftUI app (menu bar + full window). Runs via `xcrun swift run SiliconScope`.
        .executableTarget(
            name: "SiliconScope",
            dependencies: ["SiliconScopeCore", "SiliconScopeUI", .product(name: "Sparkle", package: "Sparkle")],
            resources: [.process("Resources")],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"]),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("IOKit"),
            ]
        ),

        // Unit tests for the data layer. Needs the same dynamic_lookup flag because it
        // links SiliconScopeCore, which references IOReport symbols resolved at runtime.
        .testTarget(
            name: "SiliconScopeCoreTests",
            dependencies: ["SiliconScopeCore", "SiliconScopeUI"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-undefined", "-Xlinker", "dynamic_lookup"]),
                .linkedFramework("CoreFoundation"),
                .linkedFramework("IOKit"),
            ]
        ),
    ]
)
