// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import XCTest

@testable import Empo

@MainActor
final class PackageExportMainThreadTests: XCTestCase {

    private var container: GameContainer!

    override func setUp() async throws {
        try await super.setUp()
        container = GameContainer(folderName: "export-main-thread-\(UUID().uuidString)")
        let fm = FileManager.default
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

    /// iOS stops an app whose main thread does not answer for some seconds. Apple counts a stop
    /// of 250 ms as a hang.
    func testTheExportPlanOfALargeGameLeavesTheMainThreadFree() async throws {
        let heartbeat = Task { @MainActor in
            var last = ContinuousClock.now
            var longest = Duration.zero
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(5))
                let now = ContinuousClock.now
                longest = max(longest, now - last)
                last = now
            }
            return longest
        }
        let plan = try await PackageExport.plan(game: container)
        heartbeat.cancel()
        let longest = await heartbeat.value

        XCTAssertEqual(plan.streams.first?.versionMarker.fileCount, 20_000)
        XCTAssertLessThan(longest, .milliseconds(250), "the main thread stopped for \(longest)")
    }
}
