// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import XCTest

@testable import Empo

@MainActor
final class PackageExportMainThreadTests: XCTestCase {

    /// A run that stops before `tearDown` leaves the files, so the next `setUp` removes them.
    private let container = GameContainer(folderName: "export-main-thread")

    override func setUp() async throws {
        try await super.setUp()
        let fm = FileManager.default
        try? fm.removeItem(at: container.url)
        for folder in 0..<40 {
            let directory = container.gameURL.appendingPathComponent("Graphics/\(folder)", isDirectory: true)
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            for file in 0..<500 {
                fm.createFile(atPath: directory.appendingPathComponent("\(file).png").path, contents: nil)
            }
        }
        try fm.createDirectory(at: container.empoStateURL, withIntermediateDirectories: true)
        try GameBackupSets.setMode(.slim, for: container)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: container.url)
        try await super.tearDown()
    }

    func testTheExportPlanOfALargeGameLeavesTheMainThreadFree() async throws {
        _ = VersionMarkerBuilder.make(gameDirectory: container.gameURL)
        let walk = ContinuousClock().measure {
            _ = VersionMarkerBuilder.make(gameDirectory: container.gameURL)
        }
        XCTAssertGreaterThan(walk, .milliseconds(100), "the tree is too small to show a stop")

        let start = ContinuousClock.now
        let heartbeat = Task { @MainActor in
            var last = start
            var longest = Duration.zero
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(5))
                let now = ContinuousClock.now
                longest = max(longest, now - last)
                last = now
            }
            return longest
        }
        defer { heartbeat.cancel() }
        let plan = try await PackageExport.plan(game: container)
        heartbeat.cancel()
        let longest = await heartbeat.value

        XCTAssertEqual(plan.streams.first?.versionMarker.fileCount, 20_000)
        XCTAssertLessThan(longest, walk / 4, "the main thread stopped for \(longest), the walk takes \(walk)")
    }
}
