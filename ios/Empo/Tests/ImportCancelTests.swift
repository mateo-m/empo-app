// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

@MainActor
final class ImportCancelTests: XCTestCase {
    private let library = GameLibrary.shared
    private let id = "ImportCancelTests-\(UUID().uuidString)"

    override func tearDown() {
        library.endInFlightImport(id)
        library.games.removeAll { $0.id == id }
        super.tearDown()
    }

    func testStopOfAnImportThatEndedDoesNothing() {
        library.cancelImport(id)

        XCTAssertFalse(library.isImportCancelled(id))
        library.inFlightImports.withLock { _ = $0.insert(id) }
        XCTAssertFalse(library.isImportCancelled(id))
    }

    func testStopOfAnImportInProgressCancelsItUntilItEnds() {
        library.inFlightImports.withLock { _ = $0.insert(id) }

        library.cancelImport(id)
        XCTAssertTrue(library.isImportCancelled(id))

        library.endInFlightImport(id)
        XCTAssertFalse(library.isImportCancelled(id))
    }

    func testStopOfAnUpdateThatFailedKeepsTheInstalledGame() {
        let updating = entry(.importing)
        library.games.append(entry(.ready))

        library.stopImport(of: updating)

        XCTAssertEqual(library.games.first { $0.id == id }?.status, .ready)
    }

    func testStopOfAnImportInTheLibraryCancelsItAndTakesItOut() {
        library.inFlightImports.withLock { _ = $0.insert(id) }
        let importing = entry(.importing)
        library.games.append(importing)

        library.stopImport(of: importing)

        XCTAssertTrue(library.isImportCancelled(id))
        XCTAssertFalse(library.games.contains { $0.id == id })
    }

    private func entry(_ status: GameStatus) -> GameEntry {
        GameEntry(id: id, container: nil, title: "Game", artworkPath: nil, status: status)
    }
}
