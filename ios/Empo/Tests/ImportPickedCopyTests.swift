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

    func testACancelledImportKeepsNoCopyOfTheGamesThatWait() async throws {
        let games = ["One", "Two"].map { picked.appendingPathComponent("\(UUID().uuidString)-\($0)") }
        for game in games {
            try FileManager.default.createDirectory(at: game, withIntermediateDirectories: true)
        }
        let pipeline = ImportPipeline()

        pipeline.enqueue(games)
        XCTAssertEqual(copies(of: games), 2)
        pipeline.cancelValidation()

        try await waitUntil { self.copies(of: games) == 0 }
    }

    private func copies(of games: [URL]) -> Int {
        let names = Set(games.map(\.lastPathComponent))
        let paths = FileManager.default.enumerator(atPath: ImportTemporaryDirectory.rootURL.path)
        return (paths?.allObjects as? [String] ?? [])
            .filter { names.contains(($0 as NSString).lastPathComponent) }.count
    }
}
