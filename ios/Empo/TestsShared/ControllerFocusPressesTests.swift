// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Mateo M. Additional terms apply: see ADDITIONAL-TERMS.md.

import XCTest

@testable import Empo

@MainActor
final class ControllerFocusPressesTests: XCTestCase {
    private let focus = ControllerFocus()
    private lazy var presses = ControllerFocusPresses(focus: focus) { true }

    override func setUp() async throws {
        presses.update(["used": pad("triangle", holds: [.button(.y)]), "idle": pad("y")], at: 0)
        XCTAssertEqual(focus.symbolNames[.y], "triangle")
    }

    func testTheSymbolsStayWhenAnIdleControllerLeaves() {
        presses.disconnect("idle", remaining: pad("y"))
        XCTAssertEqual(focus.symbolNames[.y], "triangle")
    }

    func testTheSymbolsChangeWhenTheUsedControllerLeaves() {
        presses.disconnect("used", remaining: pad("y"))
        XCTAssertEqual(focus.symbolNames[.y], "y")
    }

    func testAHeldButtonStopsTypingWhenTheKeyboardCloses() {
        var typed: [ControllerKeyboardShortcut] = []
        let keyboard = ControllerFocusScopeID()
        let held = ["used": pad("y", holds: [.button(.x)])]
        focus.openScope(keyboard, root: ControllerFocusScopeRoot(), dismiss: nil)
        focus.setKeyboard({ typed.append($0) }, in: keyboard)
        presses.update(held, at: 1)
        presses.update(held, at: 2)
        XCTAssertEqual(typed, [.delete, .delete])

        focus.closeScope(keyboard)
        presses.update(held, at: 3)
        focus.openScope(keyboard, root: ControllerFocusScopeRoot(), dismiss: nil)
        focus.setKeyboard({ typed.append($0) }, in: keyboard)
        presses.update(held, at: 4)
        XCTAssertEqual(typed, [.delete, .delete])
    }

    func testTheFocusShowsAtOnceOverAGameThatTheControllerPlays() {
        var isCovered = false
        let presses = ControllerFocusPresses(focus: focus) { isCovered }
        focus.deactivate()
        presses.update(["used": pad("y", holds: [.button(.a)])], at: 1)
        XCTAssertFalse(focus.isActive)

        isCovered = true
        presses.update(["used": pad("y")], at: 2)
        XCTAssertTrue(focus.isActive)
    }

    private func pad(_ symbol: String, holds buttons: Set<PadInput> = []) -> ControllerFocusPresses.Pad {
        ControllerFocusPresses.Pad(buttons: buttons) { [.y: symbol] }
    }
}
