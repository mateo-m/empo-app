// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

final class ImportTemporaryDirectoryTests: XCTestCase {
    private let fm = FileManager.default

    func testCleanupDeletesLeftoversAndKeepsTheRunningImport() throws {
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let root = base.appendingPathComponent("empo-import")
        let running = try ImportTemporaryDirectory.makeScopedDirectory(kind: .archiveImport, in: root)
        let outside = base.appendingPathComponent("empo-import-other")
        // Before each launch had its own folder, imports wrote here.
        let fromOldVersion = root.appendingPathComponent("archive-import/\(UUID().uuidString)")
        let fromKilledLaunch = root.appendingPathComponent("\(UUID().uuidString)/archive-import")
        for folder in [outside, fromOldVersion, fromKilledLaunch] {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        for folder in [running, outside, fromOldVersion, fromKilledLaunch] {
            try Data("x".utf8).write(to: folder.appendingPathComponent("Game.exe"))
        }

        ImportTemporaryDirectory.cleanupStaleDirectories(in: root)

        XCTAssertTrue(fm.fileExists(atPath: running.appendingPathComponent("Game.exe").path))
        XCTAssertTrue(fm.fileExists(atPath: outside.appendingPathComponent("Game.exe").path))
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: root.path).count, 1)
    }
}
