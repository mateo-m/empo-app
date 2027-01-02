// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import GameProbe
import SwiftUI
import XCTest

@testable import Empo

final class SaveFileEditorTests: ControllerFocusTestCase {
    private let container = GameContainer(folderName: "save-file-editor-\(UUID().uuidString)")

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(
            at: container.gameURL, withIntermediateDirectories: true)
        try Data(count: 3).write(to: container.gameURL.appendingPathComponent("Save01.dat"))
    }

    override func tearDown() async throws {
        try await super.tearDown()
        try? FileManager.default.removeItem(at: container.url)
    }

    func testASecondPressOnAFileAddsItOnlyOnce() async throws {
        var saved: [[String]] = []
        try await show(
            NavigationStack {
                SaveFileEditorView(container: container, model: .init(), canEdit: true) {
                    saved.append($0.entries.map(\.path))
                }
            })
        let addButton = focus.focusedID
        focus.handle(.activate)
        try await waitUntil {
            focus.tick()
            return focus.focusedID != nil && focus.focusedID != addButton
        }

        focus.handle(.activate)
        focus.handle(.activate)
        try await waitUntil { !saved.isEmpty }
        try await Task.sleep(for: .milliseconds(200))

        XCTAssertEqual(saved, [["Game/Save01.dat"]])
    }
}
