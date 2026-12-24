// swift-tools-version:6.0
// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

// SwiftPM downloads and unpacks every binary target of a package, also
// the ones that no product here uses. The sentry-cocoa package has 7,
// which take 3.3 GB in each DerivedData folder. This package names the
// only one that Empo links, which takes 0.4 GB.
//
// To update, copy the url and the checksum of the "Sentry" binary target
// from the Package.swift of the new sentry-cocoa release.

import PackageDescription

let package = Package(
    name: "Sentry",
    products: [
        .library(name: "Sentry", targets: ["Sentry", "SentryCppHelper"])
    ],
    targets: [
        .binaryTarget(
            name: "Sentry",
            url: "https://github.com/getsentry/sentry-cocoa/releases/download/9.32.0/Sentry.xcframework.zip",
            checksum: "ae8864b653ede36cea934552348941b92f6dcd5d7e94c3227d8a9bb168256bcc"
        ),
        // Sentry is a static library with C++ code, and a binary target
        // cannot have linker settings.
        .target(
            name: "SentryCppHelper",
            linkerSettings: [.linkedLibrary("c++")]
        ),
    ]
)
