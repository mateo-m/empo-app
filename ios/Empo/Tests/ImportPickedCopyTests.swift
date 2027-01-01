// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

@MainActor
final class ImportPickedCopyTests: XCTestCase {
    private let picked = FileManager.default.temporaryDirectory
        .appendingPathComponent("picked-\(UUID().uuidString)", isDirectory: true)

    override func tearDown() {
        try? FileManager.default.removeItem(at: picked)
        super.tearDown()
    }

    /// iOS deletes the picker's copy after a minute, and the player can
    /// take longer to answer.
    func testAnImportThatWaitsForAnAnswerDoesNotNeedThePickedCopy() async throws {
        for game in ["One", "Two"] {
            let folder = picked.appendingPathComponent(game, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for name in ["RPG_RT.ldb", "RPG_RT.lmt"] {
                try Data().write(to: folder.appendingPathComponent(name))
            }
        }
        let pipeline = ImportPipeline()

        pipeline.enqueue([picked])

        XCTAssertFalse(FileManager.default.fileExists(atPath: picked.path))
        try await waitUntil { pipeline.activePrompt != nil }
        let prompt = try XCTUnwrap(pipeline.activePrompt)
        XCTAssertEqual(prompt.choices.count, 2)
        XCTAssertEqual(prompt.request.archiveName, picked.lastPathComponent)
        XCTAssertTrue(FileManager.default.fileExists(atPath: prompt.request.sourceURL.path))

        pipeline.cancelChoice()

        XCTAssertFalse(FileManager.default.fileExists(atPath: prompt.request.sourceURL.path))
    }
}
